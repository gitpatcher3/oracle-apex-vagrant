# Increment 03 — SQLcl and ORDS Installation

Functionally qualified 1 December 2026; subsequent integrated release qualification passed. Reuse the qualified Increment 02 VM. No change to the manifest, local configuration, database installer or Oracle login environment. The latter already defines SQLCL_HOME, ORDS_HOME, ORDS_CONFIG and PATH.

## Installation

Use the existing pinned media: SQLcl 26.3.1.301.1413 and ORDS 26.3.1.303.1615. Both stages independently verify the read-only download mount and SHA256. SQLcl is extracted into /opt/oracle/sqlcl; ORDS into /opt/oracle/ords/product with separate config and logs directories. Java 21 is reused. ORDS uses the manually qualified install options: SYS, proxy user, localhost:1521/FREEPDB1, SQL Developer Web, REST Enabled SQL and DB API enabled, gateway disabled. The default pool is implicit. No APEX, HTTPS, permanent ORDS service or HTTP forwarding change is made.

From Windows PowerShell in the repository:

```powershell
git diff --check
vagrant validate
vagrant provision --provision-with sqlcl
# Stop if exit code is nonzero.
.\scripts\Install-Ords.ps1
# Stop if exit code is nonzero.
```

Unblock the reviewed helper if RemoteSigned requires it. Supply the existing SYS password and a new ORDS_PUBLIC_USER password, following the same 12–30 character policy as Increment 02. GP3 can instead supply GP3_DB_PASSWORD and GP3_ORDS_PASSWORD in the Vagrant environment. No passwords in arguments, configuration JSON or Git. Passwords are passed to ORDS through stdin; temporary plaintext in process memory/environment remains a limitation. Sensitive mode is not a vault. Logs under /var/lib/gitpatcher/ords/install.log and /opt/oracle/ords/logs may contain sensitive information; do not publish them. The pool wallet retains the database credential.

## Consolidated acceptance

```powershell
Remove-Item Env:\GP3_DB_PASSWORD, Env:\GP3_ORDS_PASSWORD -ErrorAction SilentlyContinue
vagrant provision --provision-with sqlcl,ords,ords-smoke
```

Expect SQLCL INSTALLATION VERIFIED, ORDS INSTALLATION VERIFIED, and ORDS smoke test passed with HTTP 200 or 302 and pool VALID. SQLcl checks its build and local SYSDBA access to FREEPDB1; ORDS checks its build, database accounts and default pool configuration. The smoke test uses a temporary systemd service bound to guest loopback:8080 and stops it on exit. It is explicitly selected, not part of normal provisioning. No host HTTP mapping is required. Run before Increment 05, not against an already running ORDS service. On failure inspect the named transient unit journal locally. The smoke test requires curl, already used in manual qualification; if absent, report the missing prerequisite.

## Recovery and limits

Root-only locks and in-progress/complete markers are separate for each stage. Existing unowned directories or ORDS accounts are refused. An interrupted installation requires manual review; no automatic deletion, adoption, upgrade or password reset. Repeat verification does not reinstall or rewrite the wallet. The markers are not a full file-integrity audit. Full-stack clean build, lifecycle regression and negative failure testing are deferred to final qualification. No claim of runtime qualification until the above commands pass on the target VM.

## Qualification results — 2026-12-01

All four acceptance stages completed successfully:

- Static source and Vagrant configuration validation.
- Automated SQLcl installation and SYSDBA connectivity to FREEPDB1.
- Automated ORDS installation and default connection pool configuration.
- Credential-free repeat provisioning and automated ORDS smoke testing.

Qualified results:

| Verification | Result |
|---|---|
| SQLcl build | 26.3.1.301.1413 |
| ORDS build | 26.3.1.r3031615 |
| ORDS configuration duration | 37 seconds |
| Installation media checksums | Passed |
| SQLcl database connectivity | FREEPDB1 |
| Repeat provisioning | Existing installations preserved |
| ORDS HTTP response | 302 |
| ORDS connection pool | VALID |
| Combined acceptance exit code | 0 |

### Working-directory correction

Initial SQLcl execution produced a permission warning because the oracle user inherited `/home/vagrant` as its working directory.

Both installation scripts now establish `/opt/oracle` as their working directory before executing Oracle software. Repeat provisioning confirmed that the SQLcl permission warnings were eliminated.

### Windows PowerShell script security

PowerShell scripts downloaded from the internet may carry a Mark of the Web, preventing execution under the RemoteSigned execution policy.

Git-cloned repositories will not normally encounter this issue.

After verifying and trusting the source of a downloaded ZIP archive, users may unblock the archive before extraction. Alternatively, users may unblock the reviewed PowerShell scripts within the extracted repository:

```powershell
Get-ChildItem -Path .\scripts, .\tools -Filter *.ps1 -Recurse |
    Unblock-File
```

No changes to the Windows PowerShell execution policy are required or recommended.

The future GP3 VM Setup Assistant should accommodate this requirement as part of its trusted provisioning release preparation process.

### Deferred qualification

APEX integration, HTTPS configuration and permanent ORDS service operation remain outside the scope of Increment 03.

Complete-stack clean-build and lifecycle regression testing will be performed during final release qualification.