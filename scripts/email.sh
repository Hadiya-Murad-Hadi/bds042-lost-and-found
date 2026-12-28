#!/usr/bin/env bash
# Sets the sender and receiver of the alert emails. Run on the master, from the repository root.
set -euo pipefail
[ $# -eq 2 ] || { echo "Usage: $0 <sender-gmail> <receiver-email>"; exit 1; }
SECRET=/etc/alertmanager-secret/gmail_app_password
read -rsp "Gmail App Password (Enter keeps the saved one): " PASS; echo
if [ -n "$PASS" ]; then
  printf '%s' "${PASS// /}" | sudo tee "$SECRET" >/dev/null
fi
sed -i -E "s|(smtp_from: ).*|\1$1|; s|(smtp_auth_username: ).*|\1$1|; s|(- to: ).*|\1$2|" monitoring/alertmanager.yml
docker restart alertmanager >/dev/null
sleep 3
docker ps --filter name=alertmanager --format '{{.Names}}: {{.Status}}'
grep -E 'smtp_from|- to:' monitoring/alertmanager.yml
