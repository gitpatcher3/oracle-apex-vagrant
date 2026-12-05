# Increment 07 — Independent VM Administration and Recovery

Status: existing LAB-POC qualified 2026-12-03; fresh installation and owner SSH subsequently qualified in RQ-03 and RQ-05R. Explicit locked-account migration and reload rollback remain unqualified.

## Policy

The `vagrant` account is the local administrator. Its console password is initialised from `GP3_UNIX_PASSWORD` (public tutorial default `UnixPassword01!`, isolated disposable VMs only). The `oracle` password stays locked; use `sudo -iu oracle`. SSH public-key access remains enabled; password, keyboard-interactive and direct root SSH login are disabled. Existing usable passwords are preserved. A previously completed authentication setup with a locked password is not automatically unlocked. Use `sudo passwd vagrant` explicitly for recovery or changes. Never store passwords or private keys in JSON or Git.

The optional `authentication.ownerPublicKey` is one Ed25519 public key with no options and an optional simple comment. Missing or empty means no additional key. Provisioning appends the exact key if absent, preserving existing keys. This is additive, not a synchronisation or revocation mechanism: removing or changing the JSON property does not revoke old keys. Remove obsolete authorised keys explicitly, preserving Vagrant access. Owner keys confer administrative access. Keep private keys outside the repository and back them up securely.

## Existing LAB-POC qualification

Review git diff before applying. Run `vagrant validate`, then `vagrant provision --provision-with authentication` without credentials. The manually configured password is preserved. Historical LAB-POC results apply only to its original source revision; the final implementation does not relocate the vendor configure script. No database or ORDS reinstall. Run `vagrant ssh` again and verify console login, then `sudo -iu oracle` and `sqlplus / as sysdba`. Run `./scripts/Test-VM.ps1` from PowerShell. Repeat the authentication provisioner and verifier. A different supplied password must not reset the existing one; verify the original console password still works. No destructive rebuild needed for this stage.

For an older VM with a locked vagrant password, prefer explicit `vagrant ssh` then `sudo passwd vagrant` followed by the authentication provisioner. Alternatively supply `GP3_UNIX_PASSWORD` and set `GP3_INITIALISE_UNIX_PASSWORD=true` in the process environment for the named authentication provisioner only; clear both afterwards. Do not use this to reset a previously completed setup. Fresh installs initialise automatically. Full Install-VM.ps1 now requires six credentials in non-interactive mode; all three modes include the Unix password. Individual repeat provisioning needs no password once configured.

## Independent SSH

Generate a dedicated key if desired: `ssh-keygen -t ed25519 -f "$HOME/.ssh/gp3-owner"` (choose a passphrase; do not overwrite an existing key). Copy the single public line from `gp3-owner.pub` into the optional JSON property. Run the authentication provisioner again. Use `vagrant ssh-config` to discover the actual forwarded port. For LAB-POC: `ssh -p 2222 -o IdentitiesOnly=yes -i "$HOME/.ssh/gp3-owner" vagrant@127.0.0.1`. Verify the host fingerprint independently at the VirtualBox console with `sudo ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` before accepting. If a rebuilt VM reuses a port, remove the obsolete known_hosts entry with `ssh-keygen -R "[127.0.0.1]:2222"` only after verifying the replacement identity. Do not disable host verification. Direct SSH can also use the private key reported by vagrant ssh-config.

Test password rejection with `ssh -p 2222 -o PubkeyAuthentication=no -o PreferredAuthentications=password vagrant@127.0.0.1`; expect permission denied, not a host verification error. Check the owner key works after repeat provisioning and the original Vagrant key still works. OS smoke verifies effective SSH policy for the NAT source address, password status, sudo access and configured owner key presence; it does not prove actual console password knowledge or private-key possession.

## Lifecycle limitations

OVA exports and VirtualBox clones normally retain guest credentials and host keys, but not host Vagrant project state or private keys. Console recovery is available if guest state is preserved. Configure the new SSH endpoint and verify identity. Cloning, unique SSH host keys, certificates, network mappings and Vagrant packaging/adoption require separate qualification. Do not distribute personal keys or public tutorial passwords in shared images. Existing Vagrant host-key checking behaviour is unchanged; independent SSH uses normal host verification.

## Acceptance

Static checks, existing VM authentication provisioning, console/SSH functional tests, consolidated smoke and repeat provisioning. Clean automated initialisation and non-interactive six-credential installation remain final release qualification tasks. SSH policy reload rollback is implemented but not yet tested on OL10. No change to database media, release version or HTTP policy.

## Qualification results — 2026-12-03

- Authentication provisioning and repeat provisioning completed with exit code 0, reporting existing Unix password preserved and authentication policy verified.
- Vagrant SSH remained operational. The historical candidate included legacy backup handling; this was removed from the final independent database implementation.
- Independent SSH using a passphrase-protected Ed25519 owner key succeeded; switching to oracle through sudo succeeded. The owner public key fingerprint matched the host public key. Both authorised key fingerprints remained unchanged after repeat provisioning, with no duplicate keys.
- Existing Unix password authentication was confirmed by the operator after repeat provisioning. Earlier manual VirtualBox console access and SSH password rejection had also passed.
- Database identities and HTTPS certificate fingerprint remained unchanged in the observed verification runs.
- The first consolidated verification detected a guest clock lag of approximately 38,828 seconds following suspension. All independent non-clock checks passed; HTTP was skipped. No Windows correction was offered because external NTP samples showed only approximately 1.6 seconds of host drift. A subsequent independent clock check passed at 1.540 seconds (±69 ms), approximately ten minutes after the initial measurement. Resume clock recovery remains a separate lifecycle improvement.
- Final consolidated verification: configuration, clock, OS (including authentication), database, SQLcl, services, APEX, ORDS, host TCP 1523, host TCP 8445 and host HTTPS all PASS. Host HTTP SKIP (disabled by configuration). 11 PASS, 0 FAIL, 1 SKIP; exit code 0.

### Deferred release qualification

Fresh automated initialisation and six-credential repeat preservation were subsequently qualified in RQ-03/04. Explicit locked-account migration, every initial installation mode and SSH reload failure/rollback scenarios remain unqualified. Clone/OVA recovery and unique host identities require separate qualification. No destructive rebuild was required for this increment.
