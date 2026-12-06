# RQ-05R.4 — Independent database configuration

Functionally qualified 5 December 2026; historical implementation and test plan. Based on 4807fd7 and RQ-05R.1–3.

The RPM's init script is neither executed nor modified. Its pinned original SHA-256 is verified before and after creation and on repeat provisioning. NETCA and DBCA run directly as oracle using argument arrays and installed vendor response/template/SQL files. DBCA uses stdin for the three initial passwords; this invocation succeeded on the refinement VM. No undocumented JVM prerequisite bypasses are used. The existing locks, fail-closed incomplete state, native services and readiness checks remain. Explicit datapatch execution follows the prerequisite check because DBCA skips datapatch. Review datapatch output; an empty SQL patch registry is consistent with the qualified prepatched template. Final verification checks instance and dictionary versions. No automatic recovery or database deletion is introduced.

The obsolete workaround has been removed. Existing qualified VMs must retain their original source revisions; no migration is provided. Historical documents describe their original qualification and will be reconciled at closeout.

## Staged qualification

From the refinement checkout, with the agreed local configuration and public tutorial passwords:

```powershell
vagrant validate
.\scripts\Install-VM.ps1 -UseDefaultPasswords -DatabaseOnly
vagrant provision --provision-with os-smoke
vagrant provision --provision-with database-smoke
vagrant ssh-config
vagrant ssh
```

Inspect hostname, listener, SQL patch state in all containers, saved PDB state and vendor script hash (XDB local access was not independently queried). Confirm original credentials through a host database connection. Repeat `vagrant provision --provision-with database` without credentials and compare DBIDs. If any step fails, stop and inspect root-only `/var/lib/gitpatcher/database/netca.log` and `configure.log` locally; do not publish raw logs or remove markers blindly.

After acceptance, run `Install-VM.ps1 -UseDefaultPasswords` on the same VM (not destroy/recreate). Previously completed layers verify without recreation; remaining layers install. Use the same initial credentials if using custom passwords. Then run consolidated Test-VM and agreed targeted lifecycle tests.

`-DatabaseOnly` is an optional checkpoint mode; normal installation behaviour is unchanged. All six credentials are still validated upfront. Windows/guest execution passed; see the release qualification record.
