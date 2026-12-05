#!/bin/bash
set -euo pipefail
umask 077
trap 'echo "SQLcl provisioning failed at line $LINENO" >&2' ERR
fail() { echo "ERROR: $*" >&2; exit 1; }
[[ $EUID == 0 && $# == 3 ]]

# Ensure commands executed as oracle inherit an accessible working directory.
cd /opt/oracle

media=$1; checksum=$2; version=$3
findmnt -n -o OPTIONS --mountpoint /downloads | grep -Eq '(^|,)ro(,|$)'
(cd /downloads && printf '%s  %s\n' "$checksum" "$media" | sha256sum -c -)
[[ -f /var/lib/gitpatcher/database/complete ]] || fail 'Database installation required'
export ORACLE_BASE=/opt/oracle ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree ORACLE_SID=FREE JAVA_HOME=/usr/lib/jvm/java-21-openjdk
export PATH="$JAVA_HOME/bin:$ORACLE_HOME/bin:$PATH"
state=/var/lib/gitpatcher/sqlcl
install -d -m 700 "$state"
exec 9>"$state/lock"; flock -n 9 || fail 'SQLcl provisioning already running'
verify() {
  local output
  output=$(runuser -u oracle -- /opt/oracle/sqlcl/bin/sql -version)
  printf '%s\n' "$output"
  grep -Fq "$version" <<< "$output" || fail 'Unexpected SQLcl build'
  runuser -u oracle -- /opt/oracle/sqlcl/bin/sql -s / as sysdba <<'SQL'
whenever oserror exit failure
whenever sqlerror exit failure
alter session set container=FREEPDB1;
select sys_context('USERENV','CON_NAME') container_name from dual;
exit success
SQL
}
[[ ! -e $state/in-progress ]] || fail 'Incomplete SQLcl installation; manual review required'
if [[ -f $state/complete ]]; then
  [[ $(cat "$state/complete") == "$version $checksum" ]] || fail 'SQLcl version mismatch'
  verify
  echo 'SQLCL INSTALLATION VERIFIED (existing installation preserved)'; exit 0
fi
[[ ! -e /opt/oracle/sqlcl ]] || fail 'Existing SQLcl directory; refusing adoption'
printf '%s %s\n' "$version" "$checksum" > "$state/in-progress"
echo 'Extracting SQLcl...'
# Extract as oracle into a dedicated staging directory, then publish the tree.
stage=$(mktemp -d /opt/oracle/.sqlcl-stage.XXXXXX)
trap 'rm -rf "$stage"' EXIT
chown oracle:oinstall "$stage"
runuser -u oracle -- unzip -q "/downloads/$media" -d "$stage"
[[ -x $stage/sqlcl/bin/sql ]] || fail 'Unexpected SQLcl archive layout'
mv "$stage/sqlcl" /opt/oracle/sqlcl
verify
mv "$state/in-progress" "$state/complete"
echo 'SQLCL INSTALLATION COMPLETE'
