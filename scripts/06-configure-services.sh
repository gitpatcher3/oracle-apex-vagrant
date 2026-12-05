#!/bin/bash
set -euo pipefail
umask 077
fail() { echo "ERROR: $*" >&2; exit 1; }
trap 'echo "Service provisioning failed at line $LINENO; inspect journalctl -u ords.service -b" >&2' ERR
[[ $EUID == 0 && $# == 2 ]] || fail 'Expected root and two arguments'
[[ $1 == true || $1 == false ]] || fail 'Invalid HTTP setting'
http=-1; [[ $1 != true ]] || http=8080
cd /opt/oracle
for component in database sqlcl ords apex; do
  [[ -f /var/lib/gitpatcher/$component/complete && ! -e /var/lib/gitpatcher/$component/in-progress ]] || fail "Completed $component required"
done
state=/var/lib/gitpatcher/services
install -d -m 700 "$state"
exec 9>"$state/lock"; flock -n 9 || fail 'Service provisioning already running'
root=/opt/oracle/ords; cert=$root/certs; unit=/etc/systemd/system/ords.service
as_oracle() { runuser -u oracle -- "$@"; }
ords_config() { as_oracle "$root/product/bin/ords" --config "$root/config" config "$@"; }
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk
as_oracle /usr/local/sbin/oracle-free-ready.sh
stage=$(mktemp -d "$state/stage.XXXXXX")
trap 'rm -rf "$stage"' EXIT
printf '%s' "$2" | base64 -d > "$stage/ords.service"
systemd-analyze verify "$stage/ords.service"
if [[ ! -e $cert ]]; then
  install -d -o oracle -g oinstall -m 700 "$cert"
  as_oracle openssl req -x509 -newkey rsa:2048 -sha256 -days 3650 -nodes \
    -keyout "$cert/localhost.key" -out "$cert/localhost.crt" -subj /CN=localhost \
    -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1' \
    -addext 'basicConstraints=critical,CA:FALSE' -addext 'extendedKeyUsage=serverAuth'
  as_oracle openssl pkcs8 -topk8 -inform PEM -outform DER -in "$cert/localhost.key" -out "$cert/localhost.der" -nocrypt
  chmod 600 "$cert/localhost.key" "$cert/localhost.der"
  chmod 644 "$cert/localhost.crt"
  echo 'Generated VM-local HTTPS certificate'
fi
for f in localhost.key localhost.der localhost.crt; do
  [[ -f $cert/$f && ! -L $cert/$f ]] || fail 'Incomplete certificate set; manual review required'
done
openssl x509 -in "$cert/localhost.crt" -checkend 0 -noout
openssl verify -CAfile "$cert/localhost.crt" -purpose sslserver -verify_hostname localhost "$cert/localhost.crt"
openssl verify -CAfile "$cert/localhost.crt" -purpose sslserver -verify_ip 127.0.0.1 "$cert/localhost.crt"
openssl x509 -in "$cert/localhost.crt" -pubkey -noout > "$stage/cert.pub"
openssl pkey -in "$cert/localhost.key" -pubout > "$stage/key.pub"
openssl pkey -inform DER -in "$cert/localhost.der" -pubout > "$stage/der.pub"
cmp "$stage/cert.pub" "$stage/key.pub"; cmp "$stage/cert.pub" "$stage/der.pub"
[[ $(stat -c %a "$cert") == 700 && $(stat -c %a "$cert/localhost.key") == 600 && $(stat -c %a "$cert/localhost.der") == 600 ]] || fail 'Unexpected private key permissions'
# Compare persisted settings before making changes or restarting.
settings_match() {
  python3 - "$root/config/global/settings.xml" "$http" <<'PY'
import sys, xml.etree.ElementTree as ET
entries=ET.parse(sys.argv[1]).getroot().findall('entry')
expected={'standalone.https.cert':'/opt/oracle/ords/certs/localhost.crt','standalone.https.cert.key':'/opt/oracle/ords/certs/localhost.der','standalone.https.port':'8443','standalone.http.port':sys.argv[2]}
sys.exit(0 if all([e.text for e in entries if e.get('key')==k]==[v] for k,v in expected.items()) else 1)
PY
}
if ! settings_match || ! cmp -s "$stage/ords.service" "$unit"; then
  if systemctl is-active --quiet ords.service; then systemctl stop ords.service; fi
  for port in 8080 8443; do
    if ss -H -ltn "sport = :$port" | grep -q .; then fail "Port $port occupied; stop temporary ORDS first"; fi
  done
  ords_config set standalone.https.cert "$cert/localhost.crt"
  ords_config set standalone.https.cert.key "$cert/localhost.der"
  ords_config set standalone.https.port 8443
  ords_config set standalone.http.port "$http"
  settings_match || fail 'ORDS settings verification failed'
  install -m 644 "$stage/ords.service" "$unit"
  systemctl daemon-reload
fi
systemctl enable --now ords.service
for ((attempt=1; attempt<=60; attempt++)); do
  if systemctl is-active --quiet ords.service && curl -fsS --max-time 3 --cacert "$cert/localhost.crt" https://localhost:8443/i/apex_version.txt 2>/dev/null | grep -Eq 'Oracle APEX Version:[[:space:]]*26\.2[[:space:]]*$'; then
    printf '%s\n' "$http" > "$stage/complete"; mv "$stage/complete" "$state/complete"
    openssl x509 -in "$cert/localhost.crt" -noout -fingerprint -sha256
    echo 'PERMANENT ORDS HTTPS SERVICE VERIFIED'; exit 0
  fi
  sleep 2
done
fail 'HTTPS readiness timed out'
