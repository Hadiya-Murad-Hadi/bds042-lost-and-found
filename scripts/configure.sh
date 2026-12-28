#!/usr/bin/env bash
# Fills your own values into the files. Run once, from the repository root.
set -euo pipefail
if [ $# -ne 4 ]; then
  echo "Usage: $0 <dockerhub-user> <master-private-ip> <worker-private-ip> <your-gmail>"; exit 1
fi
sed -i "s|DOCKERHUB_USER|$1|g" Jenkinsfile k8s/web-deployment.yaml
sed -i "s|MASTER_PRIVATE_IP|$2|g; s|WORKER_PRIVATE_IP|$3|g" monitoring/prometheus.yml
sed -i "s|SENDER_EMAIL|$4|g; s|RECEIVER_EMAIL|$4|g" monitoring/alertmanager.yml
echo "Done. Review the changes with: git diff"
