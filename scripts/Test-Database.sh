#!/bin/bash
set -euo pipefail
trap 'echo "Database smoke test failed at line $LINENO" >&2' ERR
[[ $EUID == 0 && $# == 1 && -f /var/lib/gitpatcher/database/complete ]]
[[ $(rpm -q oracle-ai-database-free-26ai) == "$1" ]]
systemctl is-enabled --quiet oracle-free-26ai.service
systemctl is-active --quiet oracle-free-26ai.service
cd /opt/oracle
runuser -u oracle -- /usr/local/sbin/oracle-free-ready.sh
export ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree ORACLE_BASE=/opt/oracle ORACLE_SID=FREE
export PATH="$ORACLE_HOME/bin:$PATH"
runuser -u oracle -- "$ORACLE_HOME/bin/sqlplus" -s -L / as sysdba <<'SQL'
whenever oserror exit failure
whenever sqlerror exit failure
select name, dbid, open_mode from v$database;
select name, dbid, open_mode from v$pdbs;
alter session set container=FREEPDB1;
declare
  n number;
  v varchar2(128);
begin
  if sys_context('USERENV','CON_NAME') <> 'FREEPDB1' then
    raise_application_error(-20001,'Wrong PDB');
  end if;
  select version_full into v from v$instance;
  if v <> '23.26.4.0.0' then raise_application_error(-20003,'Unexpected database version'); end if;
  select value into v from nls_database_parameters where parameter='NLS_CHARACTERSET';
  if v <> 'AL32UTF8' then raise_application_error(-20004,'Unexpected character set'); end if;
  select count(*) into n from dba_registry where status <> 'VALID' and not (comp_id='RAC' and status='OPTION OFF');
  if n <> 0 then raise_application_error(-20002,'Invalid registry components'); end if;
end;
/
select comp_id, version, status from dba_registry order by comp_id;
exit success
SQL
echo 'DATABASE SMOKE TEST PASSED'
