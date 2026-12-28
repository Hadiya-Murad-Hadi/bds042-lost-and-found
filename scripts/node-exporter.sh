#!/usr/bin/env bash
# Runs Node Exporter on port 9100 as a system service. Run on BOTH machines.
set -euo pipefail
V=1.13.1
cd "$(mktemp -d)"
curl -fsSLO "https://github.com/prometheus/node_exporter/releases/download/v$V/node_exporter-$V.linux-amd64.tar.gz"
tar xzf "node_exporter-$V.linux-amd64.tar.gz"
sudo install "node_exporter-$V.linux-amd64/node_exporter" /usr/local/bin/node_exporter
id node_exporter >/dev/null 2>&1 || sudo useradd --system --no-create-home --shell /usr/sbin/nologin node_exporter
sudo tee /etc/systemd/system/node_exporter.service >/dev/null <<'UNIT'
[Unit]
Description=Prometheus Node Exporter
After=network-online.target

[Service]
User=node_exporter
ExecStart=/usr/local/bin/node_exporter
Restart=always

[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now node_exporter
sleep 2
systemctl is-active node_exporter
