#!/bin/bash
set -euo pipefail
umask 077
trap 'echo "APEX provisioning failed at line $LINENO; inspect restricted logs before retrying." >&2' ERR
fail() { echo "ERROR: $*" >&2; exit 1; }
[[ $EUID == 0 && $# == 3 ]]
cd /opt/oracle
media=$1; checksum=$2; version=$3
public_password=${GP3_APEX_PUBLIC_PASSWORD:-}; rest_password=${GP3_APEX_REST_PASSWORD:-}; admin_password=${GP3_APEX_ADMIN_PASSWORD:-}
unset GP3_APEX_PUBLIC_PASSWORD GP3_APEX_REST_PASSWORD GP3_APEX_ADMIN_PASSWORD
[[ $version == 26.2 ]] || fail 'Unsupported APEX version'
findmnt -n -o OPTIONS --mountpoint /downloads | grep -Eq '(^|,)ro(,|$)'
(cd /downloads && printf '%s  %s\n' "$checksum" "$media" | sha256sum -c -)
for component in database sqlcl ords; do
  [[ -f /var/lib/gitpatcher/$component/complete && ! -e /var/lib/gitpatcher/$component/in-progress ]] || fail "Completed $component installation required"
done
export ORACLE_BASE=/opt/oracle ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree ORACLE_SID=FREE JAVA_HOME=/usr/lib/jvm/java-21-openjdk
export PATH="$JAVA_HOME/bin:$ORACLE_HOME/bin:$PATH"
state=/var/lib/gitpatcher/apex; root=/opt/oracle/apex; ords=/opt/oracle/ords
install -d -m 700 "$state"
exec 9>"$state/lock"; flock -n 9 || fail 'APEX provisioning already running'
as_oracle() { runuser -u oracle -- "$@"; }
sql() { as_oracle /opt/oracle/sqlcl/bin/sql -s / as sysdba; }
ords_config() { as_oracle "$ords/product/bin/ords" --config "$ords/config" config "$@"; }
as_oracle /usr/local/sbin/oracle-free-ready.sh
verify() {
  sql <<'SQL'
whenever oserror exit failure
whenever sqlerror exit failure
alter session set container=FREEPDB1;
declare
  n number;
begin
  select count(*) into n from dba_registry where comp_id='APEX' and version='26.2.0' and status='VALID';
  if n <> 1 then raise_application_error(-20001,'Unexpected APEX registry'); end if;
  select count(*) into n from dba_objects where owner in ('APEX_260200','FLOWS_FILES') and status='INVALID';
  if n <> 0 then raise_application_error(-20002,'Invalid APEX objects'); end if;
  select count(*) into n from dba_users where username in ('APEX_PUBLIC_USER','APEX_REST_PUBLIC_USER','APEX_PUBLIC_ROUTER') and account_status='OPEN';
  if n <> 3 then raise_application_error(-20003,'APEX runtime accounts not open'); end if;
  select count(distinct client) into n from dba_proxies where proxy='ORDS_PUBLIC_USER' and client in ('APEX_PUBLIC_USER','APEX_REST_PUBLIC_USER','APEX_PUBLIC_ROUTER') and authentication='NO';
  if n <> 3 then raise_application_error(-20004,'ORDS proxy grants missing'); end if;
end;
/
select comp_id, version, status from dba_registry where comp_id='APEX';
exit success
SQL
  as_oracle test -r "$root/images/apex_version.txt"
  # Verify exact persisted values without changing the configuration.
  as_oracle python3 - "$ords/config" <<'PY'
import sys, xml.etree.ElementTree as ET
from pathlib import Path
root=Path(sys.argv[1])
def check(path,key,value):
    entries=ET.parse(path).getroot().findall('entry')
    if [e.text for e in entries if e.get('key')==key] != [value]:
        raise SystemExit('Unexpected ORDS setting: '+key)
check(root/'databases/default/pool.xml','plsql.gateway.mode','proxied')
check(root/'global/settings.xml','standalone.static.path','/opt/oracle/apex/images')
check(root/'global/settings.xml','standalone.static.context.path','/i')
PY
}
[[ ! -e $state/in-progress ]] || fail 'Incomplete APEX installation; manual review required'
if [[ -f $state/complete ]]; then
  [[ $(cat "$state/complete") == "$version $checksum" ]] || fail 'APEX version mismatch'
  verify
  echo 'APEX INSTALLATION VERIFIED (existing installation preserved)'; exit 0
fi
[[ ! -e $root ]] || fail 'Existing APEX directory; refusing adoption'
command -v python3 >/dev/null || fail 'python3 required for configuration verification'
sql <<'SQL'
whenever oserror exit failure
whenever sqlerror exit failure
alter session set container=FREEPDB1;
declare n number;
begin
 select count(*) into n from dba_registry where comp_id='APEX';
 if n <> 0 then raise_application_error(-20005,'Existing APEX installation'); end if;
 select count(*) into n from dba_users where username like 'APEX\_%' escape '\' or username='FLOWS_FILES';
 if n <> 0 then raise_application_error(-20006,'Existing APEX accounts'); end if;
end;
/
exit success
SQL
for password in "$public_password" "$rest_password" "$admin_password"; do
  [[ $password =~ ^[A-Za-z][A-Za-z0-9_!]{11,29}$ && $password =~ [A-Z] && $password =~ [a-z] && $password =~ [0-9] ]] || fail 'Passwords must follow initial database password policy'
done
unset password
printf '%s %s\n' "$version" "$checksum" > "$state/in-progress"
echo 'Extracting APEX...'
stage=$(mktemp -d /opt/oracle/.apex-stage.XXXXXX)
trap 'rm -rf "$stage"' EXIT
chown oracle:oinstall "$stage"
as_oracle unzip -q "/downloads/$media" -d "$stage"
[[ -f $stage/apex/apxsilentins.sql && -d $stage/apex/images ]] || fail 'Unexpected APEX archive layout'
mv "$stage/apex" "$root"
cd "$root"
echo 'Installing APEX into FREEPDB1 (approximately 20 minutes; do not interrupt)...'
echo "Restricted output: $state/install.log; Oracle spool logs: $root"
started=$SECONDS
sql > "$state/install.log" 2>&1 <<SQL
whenever oserror exit failure
whenever sqlerror exit failure
set verify off
set echo off
alter session set container=FREEPDB1;
begin
 if sys_context('USERENV','CON_NAME') <> 'FREEPDB1' then raise_application_error(-20001,'Incorrect container'); end if;
end;
/
@apxsilentins.sql SYSAUX SYSAUX TEMP /i/ "$public_password" "$rest_password" "$admin_password"
exit success
SQL
unset public_password rest_password admin_password
echo "APEX installation completed in $((SECONDS - started)) seconds."
echo 'Configuring ORDS integration...'
ords_config set plsql.gateway.mode proxied
ords_config set standalone.static.path /opt/oracle/apex/images
ords_config set standalone.static.context.path /i
verify
mv "$state/in-progress" "$state/complete"
echo 'APEX INSTALLATION COMPLETE'
