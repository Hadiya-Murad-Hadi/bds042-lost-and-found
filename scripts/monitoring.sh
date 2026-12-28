#!/usr/bin/env bash
# Starts (or restarts) the monitoring containers on the master machine.
# Run from the repository root, after scripts/configure.sh.
set -euo pipefail
CONF="$PWD/monitoring"
SECRET=/etc/alertmanager-secret/gmail_app_password

GRAFANA_SECRET=/etc/grafana-secret/admin_password

# scripts/email.sh stores the real App Password later
if ! sudo test -s "$SECRET"; then
  sudo mkdir -p "$(dirname "$SECRET")"
  echo -n not-set | sudo tee "$SECRET" >/dev/null
  sudo chown 65534:65534 "$SECRET"   # the user Alertmanager runs as
  sudo chmod 400 "$SECRET"
fi
# Random first password for the Grafana admin
if ! sudo test -s "$GRAFANA_SECRET"; then
  sudo mkdir -p "$(dirname "$GRAFANA_SECRET")"
  openssl rand -hex 12 | tr -d '\n' | sudo tee "$GRAFANA_SECRET" >/dev/null
  sudo chown 472:0 "$GRAFANA_SECRET"   # the user Grafana runs as
  sudo chmod 400 "$GRAFANA_SECRET"
fi

# Check the files before touching the running containers
docker run --rm --entrypoint promtool -v "$CONF":/etc/prometheus:ro \
  prom/prometheus:v3.17.0 check config /etc/prometheus/prometheus.yml
docker run --rm --entrypoint amtool -v "$CONF/alertmanager.yml":/etc/alertmanager/alertmanager.yml:ro \
  -v "$SECRET":/etc/alertmanager/gmail_app_password:ro \
  prom/alertmanager:v0.35.1 check-config /etc/alertmanager/alertmanager.yml

docker network inspect monitoring >/dev/null 2>&1 || docker network create monitoring
docker rm -f prometheus alertmanager blackbox grafana >/dev/null 2>&1 || true

# Host network: from Docker's bridge network, connections to this machine's own
# NodePort sometimes lose their first packet, which adds 1 second to the probe
docker run -d --name blackbox --network host --restart unless-stopped \
  prom/blackbox-exporter:v0.30.0

docker run -d --name alertmanager --network monitoring --restart unless-stopped \
  -p 9093:9093 \
  -v "$CONF/alertmanager.yml":/etc/alertmanager/alertmanager.yml:ro \
  -v "$SECRET":/etc/alertmanager/gmail_app_password:ro \
  prom/alertmanager:v0.35.1

docker run -d --name prometheus --network monitoring --restart unless-stopped \
  -p 9090:9090 \
  -v "$CONF/prometheus.yml":/etc/prometheus/prometheus.yml:ro \
  -v "$CONF/alerts.yml":/etc/prometheus/alerts.yml:ro \
  -v prometheus-data:/prometheus \
  prom/prometheus:v3.17.0

docker run -d --name grafana --network monitoring --restart unless-stopped \
  -p 3000:3000 \
  -e GF_SECURITY_ADMIN_PASSWORD__FILE=/run/secrets/admin_password \
  -v "$GRAFANA_SECRET":/run/secrets/admin_password:ro \
  -v grafana-data:/var/lib/grafana \
  -v "$CONF/grafana/provisioning":/etc/grafana/provisioning:ro \
  -v "$CONF/grafana/dashboards":/var/lib/grafana-dashboards:ro \
  grafana/grafana:13.4.1

docker ps
