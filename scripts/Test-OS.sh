#!/bin/bash
set -euo pipefail
trap 'echo "OS smoke test failed at line $LINENO" >&2' ERR
source /etc/os-release
[[ $ID == ol && ${VERSION_ID%%.*} == 10 && $(uname -m) == x86_64 ]]
findmnt -n -o OPTIONS --mountpoint /downloads | grep -Eq '(^|,)ro(,|$)'
rpm -q oracle-ai-database-preinstall-26ai java-21-openjdk-headless openssl unzip
id oracle
getent group oinstall dba
[[ $(timedatectl show -p Timezone --value) == UTC ]]
systemctl is-enabled --quiet chronyd
systemctl is-active --quiet chronyd
grep -qx 'makestep 1.0 -1' /etc/chrony.conf
[[ -d /var/log/journal ]]
java -version
chronyc tracking
echo 'OS SMOKE TEST PASSED'
