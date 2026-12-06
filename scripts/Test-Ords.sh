#!/bin/bash
set -euo pipefail
[[ $EUID == 0 && $# == 1 ]]
cd /opt/oracle
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk
export PATH="$JAVA_HOME/bin:$PATH"
build=$(printf '%s' "$1" | sed -E 's/^([0-9]+\.[0-9]+\.[0-9]+)\.([0-9]+)\.([0-9]+)$/\1.r\2\3/')
output=$(runuser -u oracle -- /opt/oracle/ords/product/bin/ords --config /opt/oracle/ords/config --version)
printf '%s\n' "$output"
grep -Fq "$build" <<< "$output"
systemctl is-active --quiet ords.service
status=$(curl -sS --max-time 15 --cacert /opt/oracle/ords/certs/localhost.crt --output /dev/null --write-out '%{http_code}' https://localhost:8443/ords/)
[[ $status == 200 || $status == 302 ]] || { echo "FAIL: ORDS HTTP $status" >&2; exit 1; }
# Limit journal evidence to the current service invocation.
invocation=$(systemctl show -p InvocationID --value ords.service)
logs=$(journalctl _SYSTEMD_INVOCATION_ID="$invocation" --no-pager -o cat)
grep -Eq '(^|[^[:alnum:]_])VALID([^[:alnum:]_]|$)' <<< "$logs"
echo "ORDS SMOKE TEST PASSED: HTTPS $status; pool VALID"
