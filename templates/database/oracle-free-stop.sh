#!/bin/bash
set -euo pipefail
export ORACLE_BASE=/opt/oracle
export ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree
export ORACLE_SID=FREE
export PATH="$ORACLE_HOME/bin:$PATH"
if [[ "$(id -un)" != "oracle" ]]; then
    echo "ERROR: This script must run as oracle." >&2
    exit 1
fi
echo "Shutting down Oracle Database $ORACLE_SID..."
"$ORACLE_HOME/bin/sqlplus" -s -L / as sysdba <<'SQL'
whenever oserror exit failure
whenever sqlerror exit failure
shutdown immediate;
exit success
SQL
echo "Oracle Database shutdown completed."
echo "Stopping Oracle Net Listener..."
"$ORACLE_HOME/bin/lsnrctl" stop LISTENER
echo "Oracle Net Listener stopped."
