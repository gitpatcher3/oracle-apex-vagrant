# Increment 06 — Complete unattended installation and release qualification

**Status:** Qualified; original development plan below is historical. Final contract and results are in README and Release-Qualification-v0.1.0.md.

## Scope

Integrate the qualified Increments 01–05 without changing their installation scripts, manifest, network defaults or service templates. Add three independent guest smoke tests and a consolidated Windows verifier. The release remains `0.1.0-dev` until qualification and a coordinated manifest/example version update.

## Installation contract

`Install-VM.ps1` validates the Vagrant configuration and all four media checksums before collecting credentials. Interactive mode masks custom passwords and accepts the displayed tutorial suggestion on Enter; it asks for final confirmation. `-UseDefaultPasswords` explicitly selects all six public tutorial credentials. `-NonInteractive` requires all six existing process environment variables and never falls back to defaults. The switches are mutually exclusive. See README for account mapping and policy.

The helper invokes `vagrant up --provider=virtualbox --provision`, leaving all seven installation provisioners in their existing order. Smoke provisioners are `run: never` and must be explicitly requested. No destroy, automatic recovery, password reset or trust import is performed. External software or host configuration may still prompt independently. Exit 0 indicates successful provisioning; exit 1 indicates cancellation or failure. Variables created by the helper are removed in finally; caller-owned variables are retained. Managed strings and inherited environment variables are not a vault. GP3 must manage its own credential lifecycle.

## Verification contract

`Test-VM.ps1` requires a running VM. It validates configuration, invokes CheckTime v0.2 (2-second tolerance), runs all six named smoke provisioners, checks configured host TCP ports and loopback listeners, and validates host HTTPS static resources against the exported VM certificate. It checks host HTTP static resources if enabled. The public certificate is exported using the existing helper, converted from DER to temporary PEM for curl, and the temporary file is removed. No trust-store change is performed. Windows clock resync is offered only after a failed alignment test and five consistent external NTP samples showing host drift beyond two seconds. Explicit consent and administrator approval are required. Guest smoke tests check OS identity/packages/time policy, database readiness/registry and SQLcl build/PDB connectivity in addition to existing services/ORDS/APEX checks. Guest ORDS pool validation is journal-based, not continuous. Host TCP tests are not authenticated database tests. Host HTTPS explicit certificate support depends on the installed Windows curl TLS backend. Exit 0 means all checks passed; exit 1 means a check failed or could not be completed. Clock inconclusive is not treated as success.

## Historical qualification plan (not current instructions)

1. Extract the incremental ZIP over the committed Increment 05 repository. Review `git diff --check`, `git status --short`, `vagrant validate`. Unblock reviewed downloaded PowerShell scripts if required. Run `Test-VM.ps1` on the current VM to qualify the new verifier before destroying anything.
2. Validate missing/invalid non-interactive credentials fail before provisioning; ensure no caller-owned environment variables are changed. Test interactive cancellation and default acceptance. Use a disposable POC only for destructive tests. Back up anything needed and record the old certificate thumbprint before explicitly running `vagrant destroy`. Do not destroy another VM.
3. Run `Install-VM.ps1` interactively, accepting defaults (or explicitly use `-UseDefaultPasswords`), from the clean POC project. Verify all six stages finish without further prompts and exit 0. Run `Test-VM.ps1` and confirm exit 0. Qualify the other installation modes against the existing VM; existing passwords must not change. For a full independent test of supplied custom credentials, use a separate disposable clean VM if needed.
4. Export and trust the new public certificate with explicit consent, remove obsolete POC trust only after confirming its thumbprint, verify Windows curl without bypass and APEX ADMIN authentication. Verify host SQLcl SYSTEM connectivity using the actual configured password and port.
5. Create a disposable sentinel row in FREEPDB1, record DBID, certificate fingerprint and ORDS invocation ID. Run credential-free `vagrant provision` and `Test-VM.ps1`; verify the row and identities remain intact. OS provisioning may restart chronyd/journald; unchanged services provisioning should not restart ORDS.
6. Enable optional HTTP in vm-config.json, reload without provisioning, provision services, run Test-VM and verify HTTP and HTTPS. Disable HTTP again, reload and provision services; verify guest HTTP listener and Vagrant host HTTP mapping are absent, HTTPS remains valid, certificate unchanged. Restore intended configuration.
7. Run `vagrant halt`, inspect previous boot persistent journal and Oracle alert log after `vagrant up --no-provision`. Verify ORDS stopped before clean database shutdown, no unexpected crash recovery, automatic database readiness and ORDS startup. Run Test-VM and verify sentinel row. Check Windows browser authentication as appropriate.
8. Record results, known limitations and release decisions. Review repository for secrets, generated VM state and Oracle binaries. Coordinate manifest/example release version and documentation before tagging `v0.1.0`. No tag or publication is performed by this increment.

## Historical implementation limitations

Static Bash/Ruby checks only in the generation environment; Windows PowerShell and Vagrant/VirtualBox runtime tests are pending. Existing installation scripts are intentionally unchanged, including their partial-state fail-closed behaviour. No automated recovery or media downloading is introduced. Full multi-VM, clone, host sleep/hibernate and GP3 integration qualification remain future work. Public tutorial passwords are not suitable for shared or production systems.

## Consolidated verification update — 2026-12-02

The initial verifier passed all six guest tests and host checks on the existing VM after Windows resynchronisation. The guest had already corrected a 3761.59-second suspension offset; Windows was approximately 3.15 seconds ahead of external NTP. The updated verifier runs each guest smoke test separately and reports PASS/FAIL/SKIP, continuing independent checks after failures. Invalid configuration blocks dependent tests. `Test-VM.ps1 -NonInteractive` never prompts or changes clocks. Interactive verification offers Windows resync only when external NTP evidence establishes host drift; declining or failed elevation leaves the clock test failed but other checks continue. This historical verifier behaviour was superseded by Increment 08: interactive verification delegates consent-based clock recovery to SyncTime.ps1. A final clock measurement determines the clock result. Normal execution and independent failure reporting have passed runtime qualification; automated Windows clock correction remains untested.

## Optional HTTP support — deferred (2026-12-02)

HTTP listener and loopback forwarding were successfully enabled (guest 8080, host 8082). ORDS 26.3.1 secure standalone mode returned HTTP 302 with Location: https://localhost:8443/i/apex_version.txt on both guest and Windows requests. A Windows client interprets localhost as the host, where the intended HTTPS port is 8445. Both HTTP functional checks correctly failed; independent checks continued and the verifier returned 1. HTTPS remained operational and the certificate and database identities were preserved.

There is no current HTTP use case. HTTPS-only is the supported configuration for v0.1.0. The user restored httpEnabled=false, reloaded and provisioned services; consolidated verification returned 11 PASS, one HTTP SKIP and exit 0. The central Ruby validator now rejects true before provisioning. Existing HTTP implementation and tests are retained, not weakened. The original HTTP qualification plan above is superseded by this decision.

Before re-enabling HTTP in a future release, investigate supported simultaneous HTTP/HTTPS configuration, resolve redirects across differing guest/host ports, prevent cross-VM redirects, qualify both protocols and verify removal of the listener and forwarding when disabled. Remove the validator restriction only after that work is qualified. Windows runtime validation of the new rejection remains pending.
