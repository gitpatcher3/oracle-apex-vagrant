# Oracle APEX Vagrant

Reproducible Oracle Database and Oracle APEX development virtual machines using Vagrant and VirtualBox. Developed independently by [GitPatcher](https://gitpatcher.com), including for future GitPatcher3 (GP3) integration.

## Status

Version `0.1.0` targets isolated, local development and tutorial VMs. This source is a release candidate until the acceptance record in [Release qualification](docs/Release-Qualification-v0.1.0.md) is approved. Not intended for production.

## Platform

| Component | Pinned baseline |
|---|---|
| Host | Windows, PowerShell 5.1+, Vagrant, VirtualBox 7.1 tested |
| Guest | Oracle Linux 10 x86-64, box `oraclelinux/10` version `10.1.708` |
| Database | Oracle AI Database Free 26ai (23.26.4.0.0), FREEPDB1 |
| APEX | 26.2 English |
| ORDS | 26.3.1.303.1615 |
| SQLcl | 26.3.1.301.1413 |
| Java | OpenJDK 21 LTS from Oracle Linux repositories |

Installation media are pinned by SHA256 in `manifest.json`. OS packages are resolved from enabled repositories and are not frozen.

## Quick start

1. Install Vagrant, VirtualBox and Windows OpenSSH client. Ensure hardware virtualisation is available and sufficient host memory and disk space are free (default guest RAM 8 GB, two CPUs).
2. Obtain a trusted repository snapshot or clone. Run commands from its root. Copy `vm-config.example.json` to `vm-config.json` if it does not already exist. Edit the organisation/system/database codes, VM name, resources, downloads path and host ports. Use unique VM names and host ports for each VM. Keep each instance in its own Vagrant project directory.
3. Obtain the exact four installation assets from the Oracle download pages in `manifest.json`, under their applicable terms. Place them in the configured downloads directory, preserving the relative paths in the manifest:

   ```text
   Downloads/
     database/oracle-ai-database-free-26ai-23.26.4-1.el10.x86_64.rpm
     apex/apex_26.2_en.zip
     ords/ords-26.3.1.303.1615.zip
     sqlcl/sqlcl-26.3.1.301.1413.zip
   ```

4. If a downloaded ZIP or scripts are blocked by Windows RemoteSigned policy, review and verify their source before unblocking. Prefer unblocking the trusted ZIP before extraction; alternatively run `Get-ChildItem -Path .\scripts, .\tools -Filter *.ps1 -Recurse | Unblock-File`. Do not disable execution policy.
5. Run the installer and verification:

   ```powershell
   .\scripts\Install-VM.ps1
   .\scripts\Test-VM.ps1
   ```

The installer validates configuration and media, collects all credentials before starting provisioning, and runs the seven installation provisioners. Allow time for the box download and database/APEX installation. Keep the host awake. No automatic destroy or credential reset is performed. A failed partial installation is retained for investigation; do not delete state markers blindly.

## Installation modes

| Mode | Command |
|---|---|
| Interactive (Enter accepts each displayed suggestion) | `.\scripts\Install-VM.ps1` |
| Explicit tutorial defaults, no further prompts from helper | `.\scripts\Install-VM.ps1 -UseDefaultPasswords` |
| Supplied process environment credentials | `.\scripts\Install-VM.ps1 -NonInteractive` |

Public suggested passwords are for isolated disposable tutorial VMs only. Never use them for shared or production systems.

| Account | Environment variable | Suggested password |
|---|---|---|
| vagrant Unix console | `GP3_UNIX_PASSWORD` | `UnixPassword01!` |
| SYS / SYSTEM / PDBADMIN | GP3_DB_PASSWORD | `SysPassword01!` |
| ORDS_PUBLIC_USER | GP3_ORDS_PASSWORD | `OrdsPassword01!` |
| APEX_PUBLIC_USER | GP3_APEX_PUBLIC_PASSWORD | `ApexPassword01!` |
| APEX_REST_PUBLIC_USER | GP3_APEX_REST_PASSWORD | `ApexPassword01!` |
| APEX ADMIN | GP3_APEX_ADMIN_PASSWORD | `ApexPassword01!` |

All six credentials must be valid in non-interactive mode; no fallback. Use 12–30 characters, starting with a letter, including upper/lowercase and a digit; only letters, digits, underscore and exclamation mark. The caller supplies and clears its own process environment variables in non-interactive mode. The helper clears variables it creates. Process environment and managed strings are not a secure vault. Avoid debug logging or passing passwords on command lines. Existing installations retain their credentials; supplying different passwords is not a password-change operation.

For a staged database checkpoint, add `-DatabaseOnly` to the installer command. It still validates all six credentials and four media files, then runs OS, authentication and database only. Continue with the normal installer on the same VM. The database is created using installed NETCA and DBCA tools and unmodified Oracle templates; the supplied Oracle configure script is not invoked or modified. See [Increment 02](docs/Increment-02.md).

For pinned older ORDS and SQLcl releases, consult Oracle’s [ORDS downloads](https://www.oracle.com/tools/ords/ords-downloads.html) and [SQLcl downloads](https://www.oracle.com/tools/sqlcl/sqlcl-downloads.html). Verify the exact filenames and manifest SHA256; do not substitute newer builds.

## Access and certificate trust

Use the configured host ports, not necessarily the guest ports. The example configuration uses database 1524 and HTTPS 8446. Database service is `FREEPDB1`; connect to `localhost:1524/FREEPDB1` using SQLcl or GP3. Export and optionally trust the public certificate:

```powershell
.\scripts\Export-Certificate.ps1 -Trust
```

Compare the SHA256 fingerprint against provisioning output before consenting. Trust affects the Windows user account. Private keys stay in the guest. The helper prints a certificate removal command. If an old browser tab retains a Not secure badge, try a fresh InPrivate/Incognito window.

- Administration: https://localhost:8446/ords/apex_admin
- Workspace: https://localhost:8446/ords/apex

HTTPS is the only supported web protocol for the initial release. Keep `network.httpEnabled` set to `false`; the validator rejects `true`. Optional HTTP support is deferred because ORDS redirects HTTP to the guest HTTPS port, which may differ from the forwarded host port. The HTTP implementation and tests are retained for future development. All application forwards bind to loopback; SSH is explicitly loopback-bound on the required `network.sshPort` (example 2224), with automatic reassignment disabled. Port 5500 is not used.

## Lifecycle and verification

`vagrant halt` shuts down the VM; `vagrant up --no-provision` starts it without reinstalling. `Test-VM.ps1` checks clock alignment, six guest smoke tests, configured VirtualBox CPU/RAM, loopback SSH and application TCP forwarding and host HTTP(S) responses. It exports a public certificate but does not import trust. It does not authenticate as SYSTEM or APEX ADMIN; verify these separately. For a completed VM, credential-free repeat provisioning is supported by the individual provisioners. Do not use `vagrant destroy` unless you explicitly intend to delete the VM and its database.

See [Release qualification](docs/Release-Qualification-v0.1.0.md) for acceptance evidence. Future extensions include GP3 orchestration, cloning, application preparation and baselining.

## Third-party software and licence

Oracle binaries, support patches, generated VM images and private credentials are not distributed here. This is not an official Oracle product or endorsed by Oracle. Third-party software and trademarks remain subject to their owners' terms. See [Third-party notices](THIRD-PARTY-NOTICES.md). Original project source and documentation are licensed under the [MIT License](LICENSE); this does not apply to the proprietary GitPatcher3 application.

## Independent administration and recovery

Use `vagrant ssh` for normal administration, then `sudo -iu oracle` for database administration. The Unix console password is for VirtualBox console recovery, not SSH password authentication. SSH password and root login are disabled. An optional Ed25519 public key in `authentication.ownerPublicKey` provides independent SSH access; keep its private key outside the repository. Removing the configuration value does not revoke an installed key. See [Increment 07](docs/Increment-07.md).

Prefer `vagrant halt` over saving state. After `vagrant resume`, run `.\tools\SyncTime.ps1` or `.\scripts\Test-VM.ps1`. `CheckTime.ps1` only measures. SyncTime offers consent-based clock recovery; `-NonInteractive` diagnoses without initiating clock changes. Stop active database/application work before consenting. Chrony may independently step the guest clock. Consent-based Windows resync was qualified during RQ-03; failure and elevation-denial paths remain unqualified. Vagrant SSH host-key checking is inherited; independent SSH clients should verify the guest fingerprint. An unexplained VirtualBox abort after resume was recovered using `vagrant up --no-provision`; inspect logs before restarting. Guest Additions 6.0.0 versus VirtualBox 7.1 is a known baseline mismatch. See [Increment 08](docs/Increment-08.md).

### Concurrent VMs and saved-state resume

Use distinct SSH and application host ports and separate project directories. The required `network.sshPort` must be an integer from 1024 to 65535 and distinct from enabled application ports. Guest SSH remains port 22. Vagrant must reject an occupied host port rather than silently reassign it. Check actual endpoints with `vagrant ssh-config`. Do not discard saved state or destroy a VM to resolve a port collision. Older qualification configurations must retain their original source revision; do not apply the new configuration to an existing database. New guests receive a hostname derived from organisationCode and vmName (lowercase, underscores converted to hyphens, maximum 63 characters) during OS preparation before Oracle installation. Choose identities that remain unique after normalisation. Fixed SSH and hostname were qualified on DEMO-LAB-RVM, including saved-state resume alongside the earlier FVM. Occupied external host-port rejection was not separately injected.

## Isolation and distribution

The downloads folder is mounted read-only in Linux; the VirtualBox mapping may still be writable. This is not a security boundary against privileged guest users. Use trusted guests and dedicated media directories. Do not share sensitive host folders. Verify the effective mount with `findmnt -no SOURCE,FSTYPE,OPTIONS /downloads`.

Use a separate checkout per VM. Never copy `.vagrant`, private keys or generated certificates between instances. Do not expose the forwarded services to other hosts. Use unique custom passwords outside disposable tutorials. The project does not distribute Oracle media or guarantee that pinned versions remain downloadable. The OS package repositories and box availability are external dependencies. Obtain and accept third-party terms independently.

For a source-only archive use `git archive --format=zip --prefix=oracle-apex-vagrant/ --output=../oracle-apex-vagrant-source.zip HEAD`. Never publish a ZIP of the entire working directory.
