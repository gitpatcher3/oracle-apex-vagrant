#!/bin/bash
set -euo pipefail
[[ $EUID == 0 && $# == 1 && -f /var/lib/gitpatcher/services/complete ]]
for service in oracle-free-26ai.service ords.service; do
  systemctl is-enabled --quiet "$service"
  systemctl is-active --quiet "$service"
  echo "PASS: $service enabled and active"
done
cert=/opt/oracle/ords/certs/localhost.crt
curl -fsS --max-time 15 --cacert "$cert" https://localhost:8443/i/apex_version.txt | grep -E 'Oracle APEX Version:[[:space:]]*26\.2[[:space:]]*$'
if [[ $1 == true ]]; then
  curl -fsS --max-time 15 http://127.0.0.1:8080/i/apex_version.txt | grep -E 'Oracle APEX Version:[[:space:]]*26\.2[[:space:]]*$'
  echo 'PASS: HTTP enabled'
else
  [[ -z $(ss -H -ltn 'sport = :8080') ]] || { echo 'FAIL: HTTP listener present' >&2; exit 1; }
  echo 'PASS: HTTP disabled'
fi
echo 'SERVICES SMOKE TEST PASSED'
