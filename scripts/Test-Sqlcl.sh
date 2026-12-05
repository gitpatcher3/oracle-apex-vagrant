#!/bin/bash
set -euo pipefail
trap 'echo "SQLcl smoke test failed at line $LINENO" >&2' ERR
[[ $EUID == 0 && $# == 1 && -f /var/lib/gitpatcher/sqlcl/complete ]]
cd /opt/oracle
export ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree ORACLE_BASE=/opt/oracle ORACLE_SID=FREE JAVA_HOME=/usr/lib/jvm/java-21-openjdk
export PATH="$JAVA_HOME/bin:$ORACLE_HOME/bin:$PATH"
output=$(runuser -u oracle -- /opt/oracle/sqlcl/bin/sql -version)
printf '%s\n' "$output"
grep -Fq "$1" <<< "$output"
runuser -u oracle -- /opt/oracle/sqlcl/bin/sql -s / as sysdba <<'SQL'
whenever oserror exit failure
whenever sqlerror exit failure
alter session set container=FREEPDB1;
begin
  if sys_context('USERENV','CON_NAME') <> 'FREEPDB1' then
    raise_application_error(-20001,'Wrong PDB');
  end if;
end;
/
select sys_context('USERENV','CON_NAME') container_name from dual;
exit success
SQL
echo 'SQLCL SMOKE TEST PASSED'
