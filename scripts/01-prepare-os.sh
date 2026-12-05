#!/bin/bash
set -euo pipefail
trap 'echo "OS preparation failed at line $LINENO" >&2' ERR
[[ $EUID == 0 ]]
source /etc/os-release
[[ $ID == ol && ${VERSION_ID%%.*} == 10 && $(uname -m) == x86_64 ]]
# Verify the actual mount before modifying the guest.
findmnt -n -o OPTIONS --mountpoint /downloads | grep -Eq '(^|,)ro(,|$)'
# Media hashes are also checked on the guest, before package installation.
[[ $# == 2 ]]
(cd /downloads && printf '%s' "$1" | sha256sum -c -)

# Establish identity before installing Oracle; never rename an existing database.
expected_hostname=$2
[[ $expected_hostname =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]]
if [[ $(hostnamectl --static) != "$expected_hostname" ]]; then
  if rpm -q oracle-ai-database-free-26ai >/dev/null 2>&1 || [[ -e /var/lib/gitpatcher/database/in-progress || -e /var/lib/gitpatcher/database/complete ]] || grep -q '^FREE:' /etc/oratab 2>/dev/null; then
    echo 'Refusing to rename an existing Oracle installation; use a new VM.' >&2
    exit 1
  fi
  hostnamectl set-hostname "$expected_hostname"
fi
# Resolve the hostname to the NAT interface address, not loopback.
nat_ip=$(ip -4 route get 1.1.1.1 | awk '{for(i=1;i<NF;i++) if($i=="src") {print $(i+1); exit}}')
[[ $nat_ip =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ && $nat_ip != 127.* ]]
# Only replace our own managed entry; preserve vendor and user entries.
sed -i '/ # gitpatcher-vm-hostname$/d' /etc/hosts
printf '%s %s # gitpatcher-vm-hostname\n' "$nat_ip" "$expected_hostname" >> /etc/hosts
[[ $(getent ahostsv4 "$expected_hostname" | awk '{print $1}' | sort -u) == "$nat_ip" ]]
echo "Guest hostname: $expected_hostname ($nat_ip)"

dnf -y install oracle-ai-database-preinstall-26ai java-21-openjdk-headless openssl unzip
id oracle
java -version
openssl version
timedatectl set-timezone UTC
install -d -m 755 /etc/systemd/journald.conf.d /var/log/journal
cat > /etc/systemd/journald.conf.d/10-persistent.conf <<'EOF'
[Journal]
Storage=persistent
SystemMaxUse=256M
SystemKeepFree=1G
EOF
systemd-tmpfiles --create --prefix /var/log/journal
systemctl restart systemd-journald
journalctl --flush
# Accept only the qualified original or already configured policy.
mapfile -t steps < <(grep -E '^[[:space:]]*makestep[[:space:]]' /etc/chrony.conf)
[[ ${#steps[@]} == 1 ]]
case "${steps[0]}" in
 'makestep 1.0 3')
   cp -an /etc/chrony.conf /etc/chrony.conf.original
   sed -i 's/^makestep 1\.0 3$/# Local development VM: permit clock steps after resume.\nmakestep 1.0 -1/' /etc/chrony.conf
   ;;
 'makestep 1.0 -1') ;;
 *) echo 'Unexpected chrony policy; review manually' >&2; exit 1;;
esac
systemctl enable chronyd
systemctl restart chronyd
chronyc waitsync 30 0.1
chronyc tracking
rpm -q oracle-ai-database-preinstall-26ai java-21-openjdk-headless openssl unzip
journalctl --disk-usage
echo 'OS PREPARATION COMPLETE'
