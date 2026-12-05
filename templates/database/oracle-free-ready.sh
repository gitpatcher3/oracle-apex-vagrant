#!/bin/bash
set -u
export ORACLE_BASE=/opt/oracle
export ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree
export ORACLE_SID=FREE
export PATH="$ORACLE_HOME/bin:/usr/bin:/bin"
MAX_ATTEMPTS=60
RETRY_INTERVAL=5
for ((attempt=1; attempt<=MAX_ATTEMPTS; attempt++)); do
    result=$(
        timeout 15s "$ORACLE_HOME/bin/sqlplus" -s -L / as sysdba 2>&1 <<'SQL'
whenever oserror exit failure
whenever sqlerror exit failure
set heading off
set feedback off
set pagesize 0
set verify off
set echo off
select 'DATABASE_READY' from v$pdbs
where name='FREEPDB1' and open_mode='READ WRITE' and restricted='NO';
exit success
SQL
    )
    sql_rc=$?
    if [[ $sql_rc -eq 0 ]] &&
       grep -qx '[[:space:]]*DATABASE_READY[[:space:]]*' <<< "$result" &&
       timeout 3s bash -c 'echo > /dev/tcp/127.0.0.1/1521' 2>/dev/null; then
        echo 'Oracle Database FREEPDB1 is ready.'
        exit 0
    fi
    echo "Waiting for Oracle Database: attempt $attempt/$MAX_ATTEMPTS"
    if (( attempt < MAX_ATTEMPTS )); then sleep "$RETRY_INTERVAL"; fi
done
echo 'ERROR: Oracle Database readiness check failed.' >&2
exit 1
