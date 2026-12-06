#!/bin/bash
set -euo pipefail
[[ $EUID == 0 && -f /var/lib/gitpatcher/apex/complete ]]
systemctl is-active --quiet ords.service
base=https://localhost:8443
cert=/opt/oracle/ords/certs/localhost.crt
static=$(curl -fsS --cacert "$cert" --max-time 15 "$base/i/apex_version.txt")
grep -Eq 'Oracle APEX Version:[[:space:]]*26\.2[[:space:]]*$' <<< "$static"
echo "PASS: $static"
admin=$(curl -fsSL --cacert "$cert" --cookie-jar /dev/null --max-time 30 --max-redirs 8 "$base/ords/apex_admin")
if grep -Fq '<title>Oracle APEX Administration Services</title>' <<< "$admin" &&
   grep -Fq 'id="P10_USERNAME"' <<< "$admin" &&
   grep -Fq 'id="P10_PASSWORD"' <<< "$admin" &&
   grep -Fq 'Sign In to Administration' <<< "$admin"; then
  echo 'PASS: APEX Administration Services sign-in page'
else
  echo 'FAIL: Administration Services login form not recognised' >&2; exit 1
fi
workspace=$(curl -fsSL --cacert "$cert" --cookie-jar /dev/null --max-time 30 --max-redirs 8 "$base/ords/apex")
if grep -Eiq 'workspace' <<< "$workspace" && grep -Eiq 'sign.in|login' <<< "$workspace" && grep -Fq 'type="password"' <<< "$workspace"; then
  echo 'PASS: APEX Workspace sign-in page'
else
  echo 'FAIL: Workspace login form not recognised' >&2; exit 1
fi
echo 'APEX SMOKE TEST PASSED'
