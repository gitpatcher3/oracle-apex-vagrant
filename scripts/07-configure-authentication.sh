#!/bin/bash
set -euo pipefail
umask 077
fail() { echo "ERROR: $*" >&2; exit 1; }
[[ $EUID == 0 && $# == 2 ]]
password=${GP3_UNIX_PASSWORD:-}; unset GP3_UNIX_PASSWORD
[[ $1 == key:* ]]
owner=$(printf %s "${1#key:}" | base64 -d); migrate=$2
[[ $migrate == true || $migrate == false ]]
[[ -z $owner || $owner =~ ^ssh-ed25519\ [A-Za-z0-9+/]+={0,2}(\ [A-Za-z0-9_.@-]+)?$ ]]
state=/var/lib/gitpatcher/authentication
install -d -m 700 "$state"
exec 9>"$state/lock"; flock -n 9 || fail 'Authentication provisioning already running'
status=$(passwd -S vagrant | awk '{print $2}')
[[ $(passwd -S oracle | awk '{print $2}') == L ]] || fail 'Oracle password is not locked; review manually'
if [[ $status != P ]]; then
  [[ $status == L && ! -e $state/complete ]] || fail 'Unexpected account status; use explicit console recovery'
  if [[ -d /var/lib/gitpatcher/database && $migrate != true ]]; then
    fail 'Existing VM with locked password: explicit migration required'
  fi
  [[ $password =~ ^[A-Za-z][A-Za-z0-9_!]{11,29}$ && $password =~ [A-Z] && $password =~ [a-z] && $password =~ [0-9] ]] || fail 'Missing or invalid initial Unix password'
  printf 'vagrant:%s\n' "$password" | chpasswd
  echo 'Unix recovery password initialised'
else
  echo 'Existing Unix password preserved'
fi
unset password
if [[ -n $owner ]]; then
  tmp=$(mktemp "$state/key.XXXXXX")
  printf '%s\n' "$owner" > "$tmp"
  if ! ssh-keygen -lf "$tmp" >/dev/null; then rm -f "$tmp"; fail 'Invalid owner public key'; fi
  rm -f "$tmp"
  # Write as the account owner, not root; preserve existing authorised keys.
  runuser -u vagrant -- bash -c 'umask 077; cd "$HOME"; mkdir -p .ssh; chmod 700 .ssh; touch .ssh/authorized_keys; chmod 600 .ssh/authorized_keys; grep -Fxq -- "$1" .ssh/authorized_keys || printf "\n%s\n" "$1" >> .ssh/authorized_keys' _ "$owner"
  restorecon -RF /home/vagrant/.ssh
fi
policy=/etc/ssh/sshd_config.d/00-gitpatcher.conf
install -d -m 755 /etc/ssh/sshd_config.d
candidate=$(mktemp "$state/policy.XXXXXX")
cat > "$candidate" <<'POLICY'
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
PermitRootLogin no
POLICY
changed=false
if ! cmp -s "$candidate" "$policy"; then
  backup=$(mktemp "$state/previous.XXXXXX")
  existed=false
  if [[ -e $policy ]]; then cp -p "$policy" "$backup"; existed=true; fi
  install -m 644 "$candidate" "$policy"
  changed=true
fi
rm -f "$candidate"
verify_policy() {
  local effective
  sshd -t || return 1
  for user in vagrant oracle root; do
    effective=$(sshd -T -C "user=$user,host=localhost,addr=10.0.2.2") || return 1
    for setting in 'passwordauthentication no' 'kbdinteractiveauthentication no' 'pubkeyauthentication yes' 'permitrootlogin no'; do
      grep -Fxq "$setting" <<< "$effective" || return 1
    done
  done
}
if ! verify_policy || { [[ $changed == true ]] && ! systemctl reload sshd; }; then
  if [[ $changed == true ]]; then
    if [[ $existed == true ]]; then cp -p "$backup" "$policy"; else rm -f "$policy"; fi
    sshd -t && systemctl reload sshd || true
    rm -f "$backup"
  fi
  fail 'SSH policy verification or reload failed; previous policy restored if changed'
fi
if [[ $changed == true ]]; then rm -f "$backup"; fi
printf '1\n' > "$state/complete"
echo 'AUTHENTICATION POLICY VERIFIED'
