FROM rocker/r-ver:4.4.1

RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 python3-pip python3-venv libcurl4-openssl-dev libssl-dev libxml2-dev \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt /tmp/requirements.txt
RUN python3 -m venv /opt/venv && /opt/venv/bin/pip install -r /tmp/requirements.txt
ENV RETICULATE_PYTHON=/opt/venv/bin/python

RUN R -e "install.packages(c('shiny','reticulate','ggplot2'), repos='https://cloud.r-project.org')"

WORKDIR /app
COPY . /app

EXPOSE 3838
CMD ["R", "-e", "shiny::runApp('/app', host='0.0.0.0', port=3838)"]
