#!/bin/bash
set -euo pipefail
umask 077
trap 'echo "Database provisioning failed at line $LINENO; inspect guest logs before retrying." >&2' ERR
fail() { echo "ERROR: $*" >&2; exit 1; }
echo 'Verifying operating system and database installation media...'
[[ $EUID == 0 && $# == 9 ]]
source /etc/os-release
[[ $ID == ol && ${VERSION_ID%%.*} == 10 && $(uname -m) == x86_64 ]]
findmnt -n -o OPTIONS --mountpoint /downloads | grep -Eq '(^|,)ro(,|$)'
rpm -q oracle-ai-database-preinstall-26ai
media=$1; checksum=$2; expected=$3; original=$4
password=${GP3_DB_PASSWORD:-}; unset GP3_DB_PASSWORD
(cd /downloads && printf '%s  %s\n' "$checksum" "$media" | sha256sum -c -)
export ORACLE_BASE=/opt/oracle ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree ORACLE_SID=FREE
export PATH="$ORACLE_HOME/bin:$PATH"
unit=oracle-free-26ai.service
state=/var/lib/gitpatcher/database
install -d -m 700 "$state"
exec 9>"$state/lock"; flock -n 9 || fail 'Another database provisioner is running'
stage=$(mktemp -d); trap 'rm -rf "$stage"' EXIT
shift 4
for name in oracle-free-start.sh oracle-free-stop.sh oracle-free-ready.sh oracle-free-26ai.service oracle-env.sh; do
  printf '%s' "$1" | base64 -d > "$stage/$name"; shift
  if [[ $name == *.sh ]]; then bash -n "$stage/$name"; fi
done
as_oracle() { runuser -u oracle -- "$@"; }
vendor_integrity() {
  printf '%s  %s\n' "$original" /etc/init.d/oracle-free-26ai | sha256sum -c -
}
ready() { as_oracle /usr/local/sbin/oracle-free-ready.sh; }
verify() {
  as_oracle "$ORACLE_HOME/bin/sqlplus" -s -L / as sysdba <<'SQL'
whenever oserror exit failure
whenever sqlerror exit failure
set serveroutput on
alter session set container=FREEPDB1;
declare
 n number;
 v varchar2(100);
begin
 select version_full into v from v$instance;
 if v != '23.26.4.0.0' then raise_application_error(-20003,'Unexpected database version'); end if;
 select count(*) into n from dba_registry where status not in ('VALID','OPTION OFF');
 if n != 0 then raise_application_error(-20001,'Invalid database components'); end if;
 select value into v from nls_database_parameters where parameter='NLS_CHARACTERSET';
 if v != 'AL32UTF8' then raise_application_error(-20002,'Unexpected character set'); end if;
end;
/
declare
 n number;
begin
 select count(*)
   into n
   from dba_registry
  where comp_id in ('CATALOG', 'CATPROC')
    and version_full = '23.26.4.0.0'
    and status = 'VALID';

 if n != 2 then
   raise_application_error(
     -20004,
     'Unexpected database dictionary version or status'
   );
 end if;

 dbms_output.put_line('Database dictionary versions verified');
end;
/
select banner_full from v$version;
select comp_id, status from dba_registry;
select patch_id, action, status, description from dba_registry_sqlpatch;
exit success
SQL
}
installed=$(rpm -q oracle-ai-database-free-26ai 2>/dev/null || true)
if [[ -f $state/complete ]]; then
  echo 'Existing completed installation detected; verifying without reconfiguration...'
  [[ $(cat "$state/complete") == "$expected" && $installed == "$expected" ]] || fail 'Unexpected completed installation version'
  for name in oracle-free-start.sh oracle-free-stop.sh oracle-free-ready.sh; do cmp "$stage/$name" "/usr/local/sbin/$name" || fail 'Lifecycle script drift'; done
  cmp "$stage/$unit" "/etc/systemd/system/$unit" || fail 'Service definition drift'
  vendor_integrity
  systemctl is-enabled "$unit"
  systemctl start "$unit"
  ready; verify
  for process in ora_pmon_free tnslsnr; do
    pid=$(pgrep -x "$process"); grep -Fxq "0::/system.slice/$unit" "/proc/$pid/cgroup" || fail 'Unexpected process ownership'
  done
  echo 'DATABASE INSTALLATION VERIFIED (existing database preserved)'; exit 0
fi
[[ ! -e $state/in-progress ]] || fail 'Previous incomplete installation; manual review required'
[[ ! -e /etc/systemd/system/$unit && ! -e /opt/oracle/oradata/FREE ]] || fail 'Existing database or service; refusing adoption'
if [[ -f /etc/oratab ]] && grep -q '^FREE:' /etc/oratab; then fail 'Existing FREE registration'; fi
if pgrep -x ora_pmon_free || pgrep -x tnslsnr; then fail 'Existing Oracle processes'; fi
[[ $password =~ ^[A-Za-z][A-Za-z0-9_!]{11,29}$ && $password =~ [A-Z] && $password =~ [a-z] && $password =~ [0-9] ]] || fail 'Initial password must be 12-30 characters, start with a letter, include upper/lower/digit; only letters, digits, underscore, !'
if [[ $installed != "$expected" ]]; then
  if rpm -q oracle-ai-database-free-26ai >/dev/null 2>&1; then fail 'Unexpected installed RPM'; fi
fi
printf '%s\n' "$expected" > "$state/in-progress"
echo 'Preparing Oracle Database RPM installation...'
if [[ $installed != "$expected" ]]; then dnf -y install "/downloads/$media"; fi
actual=$(rpm -q oracle-ai-database-free-26ai)

if [[ "$actual" != "$expected" ]]; then
    echo "ERROR: Installed Oracle Database RPM identity mismatch." >&2
    echo "Expected: $expected" >&2
    echo "Actual:   $actual" >&2
    exit 1
fi

echo "Verified installed Oracle Database RPM: $actual"
vendor_integrity
cd /opt/oracle
unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY
# Use installed Oracle tools and templates directly; never invoke vendor configure.
netca_args=(/silent /orahome "$ORACLE_HOME" /orahnam OraHomeFree
  /instype typical /responseFile "$ORACLE_HOME/network/install/netca_typ.rsp"
  /lisport 1521 /listenerparameters DEFAULT_SERVICE=FREE)
echo 'Configuring Oracle Net listener...'
as_oracle "$ORACLE_HOME/bin/netca" "${netca_args[@]}" > "$state/netca.log" 2>&1
if ! as_oracle "$ORACLE_HOME/bin/lsnrctl" status LISTENER >> "$state/netca.log" 2>&1; then
  as_oracle "$ORACLE_HOME/bin/lsnrctl" start LISTENER >> "$state/netca.log" 2>&1
fi
as_oracle "$ORACLE_HOME/bin/lsnrctl" status LISTENER >> "$state/netca.log" 2>&1
echo 'Creating FREE and FREEPDB1 using DBCA...'
echo "Configuration output is retained in $state/configure.log (root-only)."
configure_started=$SECONDS
dbca_args=(-silent -createDatabase -templateName FREE_Database.dbc
  -gdbName FREE -sid FREE -characterSet AL32UTF8 -numberOfPDBs 1
  -pdbName FREEPDB1 -databaseConfigType SINGLE -emConfiguration NONE
  -configureTDE false -listeners LISTENER -skipDatapatch
  -customScripts "$ORACLE_HOME/assistants/dbca/postdb_creation.sql")
# DBCA's interactive password prompts in silent mode are fed through stdin.
# Do not put credentials in command arguments or a persistent response file.
printf '%s\n' "$password" "$password" "$password" | as_oracle "$ORACLE_HOME/bin/dbca" "${dbca_args[@]}" > "$state/configure.log" 2>&1
unset password
vendor_integrity
echo "Database configuration completed in $((SECONDS - configure_started)) seconds."
echo 'Installing lifecycle scripts and verifying database readiness...'
install -o root -g root -m 755 "$stage/"oracle-free-{start,stop,ready}.sh /usr/local/sbin/
ready
echo 'Checking SQL patch state...'
as_oracle "$ORACLE_HOME/OPatch/datapatch" -prereq
as_oracle "$ORACLE_HOME/OPatch/datapatch" -verbose
verify
echo 'Installing Oracle login environment...'
install -d -o oracle -g oinstall -m 750 /home/oracle/bin
install -o oracle -g oinstall -m 640 "$stage/oracle-env.sh" /home/oracle/bin/oracle-env.sh
line='[ -r "$HOME/bin/oracle-env.sh" ] && . "$HOME/bin/oracle-env.sh"'
as_oracle bash -c 'grep -Fxq "$1" /home/oracle/.bash_profile || printf "\n%s\n" "$1" >> /home/oracle/.bash_profile' _ "$line"
echo 'Stopping the initial database before native systemd registration...'
# Initial configuration started processes outside the native service; stop cleanly first.
as_oracle /usr/local/sbin/oracle-free-stop.sh
if pgrep -x ora_pmon_free || pgrep -x tnslsnr; then fail 'Oracle processes remain after shutdown'; fi
echo 'Installing and starting native systemd service...'
systemd-analyze verify "$stage/$unit"
install -o root -g root -m 644 "$stage/$unit" "/etc/systemd/system/$unit"
systemctl daemon-reload
systemctl enable "$unit"
systemctl start "$unit"
echo 'Performing final database verification...'
ready; verify
for process in ora_pmon_free tnslsnr; do
  pid=$(pgrep -x "$process"); grep -Fxq "0::/system.slice/$unit" "/proc/$pid/cgroup" || fail 'Unexpected process ownership'
done
mv "$state/in-progress" "$state/complete"
echo 'DATABASE INSTALLATION COMPLETE'
