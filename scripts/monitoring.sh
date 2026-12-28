#!/usr/bin/env bash
# Starts (or restarts) the monitoring containers on the master machine.
# Run from the repository root, after scripts/configure.sh.
set -euo pipefail
CONF="$PWD/monitoring"
SECRET=/etc/alertmanager-secret/gmail_app_password

if ! sudo test -s "$SECRET"; then
  read -rsp "Gmail App Password: " PASS; echo
  sudo mkdir -p "$(dirname "$SECRET")"
  printf '%s' "${PASS// /}" | sudo tee "$SECRET" >/dev/null
  sudo chown 65534:65534 "$SECRET"   # the user Alertmanager runs as
  sudo chmod 400 "$SECRET"
fi

# Check the files before touching the running containers
docker run --rm --entrypoint promtool -v "$CONF":/etc/prometheus:ro \
  prom/prometheus:v3.17.0 check config /etc/prometheus/prometheus.yml
docker run --rm --entrypoint amtool -v "$CONF/alertmanager.yml":/etc/alertmanager/alertmanager.yml:ro \
  -v "$SECRET":/etc/alertmanager/gmail_app_password:ro \
  prom/alertmanager:v0.35.1 check-config /etc/alertmanager/alertmanager.yml

docker network inspect monitoring >/dev/null 2>&1 || docker network create monitoring
docker rm -f prometheus alertmanager blackbox grafana >/dev/null 2>&1 || true

docker run -d --name blackbox --network monitoring --restart unless-stopped \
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
  -v grafana-data:/var/lib/grafana \
  -v "$CONF/grafana/provisioning":/etc/grafana/provisioning:ro \
  -v "$CONF/grafana/dashboards":/var/lib/grafana-dashboards:ro \
  grafana/grafana:13.4.1

docker ps
