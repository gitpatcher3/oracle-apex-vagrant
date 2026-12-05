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
[[ $(passwd -S vagrant | awk '{print $2}') == P ]]
[[ $(passwd -S oracle | awk '{print $2}') == L ]]
[[ -f /var/lib/gitpatcher/authentication/complete ]]
sshd -t
for user in vagrant oracle root; do
  effective=$(sshd -T -C "user=$user,host=localhost,addr=10.0.2.2")
  for setting in 'passwordauthentication no' 'kbdinteractiveauthentication no' 'pubkeyauthentication yes' 'permitrootlogin no'; do
    grep -Fxq "$setting" <<< "$effective"
  done
done
[[ $(runuser -u vagrant -- sudo -n -iu oracle id -un) == oracle ]]
[[ ! -e /etc/init.d/oracle-free-26ai.original ]]
[[ $# == 2 && $1 == key:* ]]
[[ $(hostnamectl --static) == "$2" && $(hostname) == "$2" ]]
nat_ip=$(ip -4 route get 1.1.1.1 | awk '{for(i=1;i<NF;i++) if($i=="src") {print $(i+1); exit}}')
[[ -n $nat_ip && $nat_ip != 127.* ]]
[[ $(getent ahostsv4 "$2" | awk '{print $1}' | sort -u) == "$nat_ip" ]]
echo "PASS: Guest hostname $2 resolves to $nat_ip"
owner=$(printf %s "${1#key:}" | base64 -d)
if [[ -n $owner ]]; then
  runuser -u vagrant -- grep -Fxq -- "$owner" /home/vagrant/.ssh/authorized_keys
fi
echo 'AUTHENTICATION SMOKE TEST PASSED' 
echo 'OS SMOKE TEST PASSED' 
