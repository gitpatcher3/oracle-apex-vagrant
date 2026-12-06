#!/bin/bash
set -euo pipefail
umask 077
trap 'echo "ORDS provisioning failed at line $LINENO; inspect restricted logs before retrying." >&2' ERR
fail() { echo "ERROR: $*" >&2; exit 1; }
[[ $EUID == 0 && $# == 3 ]]

# Ensure commands executed as oracle inherit an accessible working directory.
cd /opt/oracle

media=$1; checksum=$2; version=$3
sys_password=${GP3_DB_PASSWORD:-}; ords_password=${GP3_ORDS_PASSWORD:-}
unset GP3_DB_PASSWORD GP3_ORDS_PASSWORD
findmnt -n -o OPTIONS --mountpoint /downloads | grep -Eq '(^|,)ro(,|$)'
(cd /downloads && printf '%s  %s\n' "$checksum" "$media" | sha256sum -c -)
[[ -f /var/lib/gitpatcher/database/complete && -f /var/lib/gitpatcher/sqlcl/complete ]] || fail 'Database and SQLcl installation required'
export ORACLE_BASE=/opt/oracle ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree ORACLE_SID=FREE JAVA_HOME=/usr/lib/jvm/java-21-openjdk
export PATH="$JAVA_HOME/bin:$ORACLE_HOME/bin:$PATH"
root=/opt/oracle/ords; state=/var/lib/gitpatcher/ords
install -d -m 700 "$state"
exec 9>"$state/lock"; flock -n 9 || fail 'ORDS provisioning already running'
as_oracle() { runuser -u oracle -- "$@"; }
as_oracle /usr/local/sbin/oracle-free-ready.sh
users() {
  as_oracle "$ORACLE_HOME/bin/sqlplus" -s -L / as sysdba <<'SQL'
whenever oserror exit failure
whenever sqlerror exit failure
set heading off feedback off pagesize 0 verify off
alter session set container=FREEPDB1;
select count(*) from dba_users where username in ('ORDS_METADATA','ORDS_PUBLIC_USER');
exit success
SQL
}
verify() {
  local output build count
  # ORDS reports 26.3.1.r3031615 for archive 26.3.1.303.1615.
  build=$(printf '%s' "$version" | sed -E 's/^([0-9]+\.[0-9]+\.[0-9]+)\.([0-9]+)\.([0-9]+)$/\1.r\2\3/')
  output=$(as_oracle "$root/product/bin/ords" --config "$root/config" --version)
  printf '%s\n' "$output"
  grep -Fq "$build" <<< "$output" || fail 'Unexpected ORDS build'
  count=$(users); [[ $count =~ ^[[:space:]]*2[[:space:]]*$ ]] || fail 'ORDS database accounts missing'
  [[ -f $root/config/databases/default/pool.xml ]] || fail 'Default pool configuration missing'
  as_oracle test -r "$root/config/databases/default/pool.xml"
}
[[ ! -e $state/in-progress ]] || fail 'Incomplete ORDS installation; manual review required'
if [[ -f $state/complete ]]; then
  [[ $(cat "$state/complete") == "$version $checksum" ]] || fail 'ORDS version mismatch'
  verify
  echo 'ORDS INSTALLATION VERIFIED (existing installation preserved)'; exit 0
fi
[[ ! -e $root ]] || fail 'Existing ORDS directory; refusing adoption'
count=$(users); [[ $count =~ ^[[:space:]]*0[[:space:]]*$ ]] || fail 'Existing ORDS database accounts; refusing adoption'
for password in "$sys_password" "$ords_password"; do
  [[ $password =~ ^[A-Za-z][A-Za-z0-9_!]{11,29}$ && $password =~ [A-Z] && $password =~ [a-z] && $password =~ [0-9] ]] || fail 'Passwords must follow the initial database password policy'
done
unset password
printf '%s %s\n' "$version" "$checksum" > "$state/in-progress"
echo 'Extracting ORDS...'
install -d -o oracle -g oinstall -m 750 "$root" "$root/product" "$root/config" "$root/logs"
as_oracle unzip -q "/downloads/$media" -d "$root/product"
echo 'Installing ORDS metadata and default connection pool (restricted logs)...'
started=$SECONDS
printf '%s\n%s\n' "$sys_password" "$ords_password" | as_oracle "$root/product/bin/ords" --config "$root/config" install \
  --admin-user SYS --proxy-user --db-hostname localhost --db-port 1521 --db-servicename FREEPDB1 \
  --feature-sdw true --feature-rest-enabled-sql true --feature-db-api true --gateway-mode disabled \
  --log-folder "$root/logs" --password-stdin > "$state/install.log" 2>&1
unset sys_password ords_password
echo "ORDS configuration completed in $((SECONDS - started)) seconds."
verify
mv "$state/in-progress" "$state/complete"
echo 'ORDS INSTALLATION COMPLETE'
