# Release qualification — v0.1.0

Status: RQ-03/04 and RQ-05R targeted functional qualification complete 5 December 2026; final distribution review and approval pending. Historical candidate results below are retained; final implementation baseline is 0404c8b.
Candidate tested: 6e4dae5 (incremental-build), release 0.1.0.
Baseline: supplied repository HEAD 0309dc1, incremental-build. Increments 01–08 are qualified within their recorded scope; this is not final release approval.

## RQ-02 changes (historical candidate)

- Manifest and example release set to 0.1.0; no media/version/hash changes.
- Example DEMO-LAB-FVM, ports 1524/8446 (HTTP disabled), 8 GB/2 CPUs. Check availability and host capacity.
- Explicit loopback SSH forwarding with Vagrant auto-correction; verify actual SSH listener and endpoint.
- Verify configured VirtualBox memory/CPU allocation, running DB version and PDB character set, ORDS build. Existing smoke tests retained.
- Linux read-only downloads mount already checked. Host-side read-only mapping deferred pending provider qualification; do not claim a privileged-guest security boundary.
- Public README and acceptance procedure. No changes to installation scripts, credentials, service units or clock recovery.

## RQ-03 — independent clean build (historical procedure)

Commit candidate changes on incremental-build before creating a separate source checkout. Keep LAB-POC and its local configuration intact. From the existing repo:

```powershell
git status --short
git diff --check
git clone --branch incremental-build --single-branch . C:/GitRepos/VAGRANT/oracle-apex-vagrant-rq
Set-Location C:/GitRepos/VAGRANT/oracle-apex-vagrant-rq
Copy-Item vm-config.example.json vm-config.json
```

Edit downloadsPath if needed and optionally set ownerPublicKey to an existing trusted Ed25519 public key (not private key). Check host ports 1524/8446 and available RAM/disk. Do not copy .vagrant. Run `vagrant validate` and `./scripts/Test-Media.ps1`; both must exit 0. Temporarily test invalid release, duplicate application ports and httpEnabled=true in the new local config; each must fail validation. Restore valid config. With all six GP3 credential environment variables absent, `./scripts/Install-VM.ps1 -NonInteractive` must fail before VM creation. Check `vagrant status`.

Run `./scripts/Install-VM.ps1` with six valid credentials (custom recommended; public defaults only for disposable isolated qualification). Record exit 0, elapsed time, DBID/PDB ID, certificate fingerprint, VM UUID and actual SSH port. Run `./scripts/Test-VM.ps1 -NonInteractive`; expected 13 PASS, 0 FAIL, 1 SKIP (HTTP), exit 0. If clock fails, diagnose using SyncTime and obtain explicit consent before recovery. Do not delete partial state markers or destroy automatically.

## RQ-04 — regression and lifecycle (historical procedure)

Record PASS/FAIL/DEFERRED with evidence for each item:

- [x] Fresh console password login, Vagrant SSH, owner key login if configured, sudo to oracle; password-only SSH rejected.
- [x] Windows SQLcl: `sql system@localhost:1524/FREEPDB1` (password prompted); query `sys_context('USERENV','CON_NAME')` and verify FREEPDB1.
- [x] Export certificate, compare fingerprint, optionally trust with `./scripts/Export-Certificate.ps1 -Trust`; authenticate ADMIN at https://localhost:8446/ords/apex_admin; workspace sign-in page loads.
- [x] Create a disposable sentinel table in a dedicated test schema in FREEPDB1; insert and commit a known row. Record row and DB/PDB IDs.
- [x] Repeat installer with different valid supplied credentials using NonInteractive (caller clears environment afterwards); exit 0, original credentials still work, sentinel row and certificate unchanged. Never log passwords. Verify all six credential paths as applicable; repeat does not prove initial installation via every mode.
- [x] `vagrant halt`, then `vagrant up --no-provision`; verify sentinel, authenticated access and consolidated smoke tests. Inspect DB/ORDS shutdown/startup journal if failure.
- [x] Confirm LAB-POC and DEMO-LAB-FVM have different UUIDs, Vagrant keys, SSH ports, DB IDs and certificate fingerprints; verify both concurrently if host capacity permits. Do not modify LAB-POC configuration to make this pass.
- [x] Confirm read-only guest mount and loopback listeners; host-side mapping limitation recorded.

## RQ-05 — distribution and security

- [ ] Test source-only archive in a clean directory (no .git or .vagrant required); validate and media preflight. Decide whether a second complete installation is needed based on differences.
- [ ] Review all refs and history for credentials/private material, including beforeSquash tag; decide what to publish. Check tracked files and generated archive; no Oracle media, keys, local configs, logs or VM state.
- [ ] Confirm availability of pinned Oracle media/box and applicable third-party terms. No redistribution of vendor binaries or VM images.
- [ ] Review README instructions and known limitations; verify source archive checksum.

## RQ-06 — approval

Record candidate commit, host/Vagrant/VirtualBox versions, test evidence, unresolved issues and explicit acceptance. Promote qualified source to master using agreed Git strategy; tag v0.1.0 only after approval. Publish source-only archive and checksum. No automatic push, tag or visibility change.

## Deferred risks and decisions

Windows clock correction with consent succeeded in RQ-03; elevation failure, declined consent and NTP failure paths remain unqualified; chrony may step clocks independently; Vagrant host-key policy inherited; native process deadlines incomplete. One unexplained VirtualBox abort after resume, recovered without provisioning; Guest Additions mismatch remains. Prefer halt/start. Explicit Unix password migration and SSH reload rollback paths remain unqualified. Host-side read-only mapping and optional HTTP deferred. Cloning, OVA, GP3 orchestration and full application deployment are outside this release. Review each deferred item before release approval; no claim of exhaustive security or production readiness.

## Acceptance record

RQ-02 static checks: see accompanying delivery report. RQ-03 and RQ-04 passed within the scope recorded below. RQ-05 and RQ-06 pending. No release tag or publication authorised by this document.


## RQ-03 execution record — 4 December 2026

Independent checkout, no copied Vagrant state. DEMO-LAB-FVM (UUID 24a36126-05df-4411-b008-8ceb8a17343f), 8192 MB, 2 CPUs. Configuration and four media checks passed. NonInteractive clean installation with six tutorial credentials and configured owner public key completed in 00:34:57.7358239, exit 0. Database DBID 1523167382, FREEPDB1 DBID 2136289694. Certificate SHA256 3E:B7:2D:E1:E1:38:63:E6:B7:42:A2:87:5D:DD:CE:FD:2A:7C:85:BB:F7:54:98:0C:35:C7:7D:37:1F:5E:57:26.

Initial verification: 12 PASS, 1 FAIL (clock), 1 SKIP. External NTP confirmed Windows clock error about 2.97 seconds; consent-based Windows resync succeeded. Final verification: 13 PASS, 0 FAIL, 1 SKIP, exit 0; offset -62.5 ms ±65.5 ms. Clean installation accepted. Candidate-specific negative preflight checks (invalid release, duplicate ports, HTTP enabled and missing six credentials) were not evidenced in the supplied RQ-03 results; retain for RQ-05 rather than mark passed.

## RQ-04 execution record — 4–5 December 2026

### A — Authenticated access: PASS

Windows SQLcl SYSTEM connection on 1524 reached FREEPDB1, database version 23.26.4.0.0, AL32UTF8, APEX 26.2.0. Public certificate fingerprint verified and explicitly trusted in CurrentUser Root; Windows curl HTTPS without bypass and browser ADMIN authentication succeeded; workspace sign-in page loaded. Dedicated GP3_QUALIFICATION.PROVISION_TEST sentinel committed: ID 1, message `GP3 v0.1.0 - RQ-04 data preservation test`, timestamp 2026-12-04 11:36:49.467999000.

### B — Independent administration: PASS

Vagrant SSH, independent Vagrant-key SSH, owner Ed25519 key SSH, VirtualBox console password and sudo to oracle verified. Oracle account locked, SSH password and root login disabled; password-only SSH rejected (255). SQLcl local SYSDBA verified database and sentinel. Stale Windows known_hosts entry at port 2222 resolved after comparing the new guest fingerprint. Owner key configured before installation; private key not copied to guest. Interactive silent SQLPlus appeared unresponsive; SQLcl succeeded, cause not established.

### C — Repeat provisioning and preservation: PASS

NonInteractive repeat with six deliberately different valid credential inputs completed in 00:01:19.9585687, exit 0. All seven installation provisioners verified existing installation; OS preparation refreshed chrony state. Verification 13 PASS, 0 FAIL, 1 SKIP. Original Unix console, SYSTEM, ORDS_PUBLIC_USER, APEX_PUBLIC_USER, APEX_REST_PUBLIC_USER and APEX ADMIN credentials still worked; SYS and PDBADMIN were not separately authenticated. DB/PDB IDs, sentinel, certificate and two authorised keys unchanged. Database and ORDS service invocation IDs unchanged; ORDS PID 16401 unchanged. No negative login tests with replacement credentials performed.

### D — Graceful shutdown and cold startup: PASS

Halt exit 0 (16.03 s), poweroff; up --no-provision exit 0 (51.74 s). Journal showed ORDS stopped before database; database closed, dismounted and shut down, listener stopped. Next boot database readiness preceded ORDS startup. Alert excerpt showed cleanly closed PDBs and no evidence of actual redo replay. Verification 13 PASS, 0 FAIL, 1 SKIP; original SYSTEM login, DB/PDB IDs, sentinel and certificate preserved. Subsequent Windows update restart occurred after host hibernation with VM already suspended; not evidence of abrupt running-database recovery.

### E — Concurrent VM operation: PASS with documented limitation

Original MAXT-LAB-POC retained release 0.1.0-dev at 0309dc1 on qualified-increments-01-08; candidate remained at 6e4dae5. Both configured 8192 MB / 2 CPUs. Host available RAM before second startup 12.62 GB; with both running 9.31 GB of 27.78 GB (point-in-time, not load qualification).

Initial saved-state resume failed (exit 1) because port 2222 was occupied; saved state preserved. Controlled workaround: gracefully halt candidate, resume original, recover clock, cold-start candidate without provisioning. Candidate automatically reassigned SSH 2222 to 2200. Guest clock initially behind by 120657.768 seconds; consent-based chrony recovery followed by independent retries reached 440 ms ±56 ms. Exact causality versus ongoing chrony synchronisation not established.

| Attribute | MAXT-LAB-POC | DEMO-LAB-FVM |
|---|---|---|
| VirtualBox UUID | 542abf5d-8732-4573-810b-045ca222299b | 24a36126-05df-4411-b008-8ceb8a17343f |
| Database / HTTPS / SSH host ports | 1523 / 8445 / 2222 | 1524 / 8446 / 2200 |
| DBID / PDB DBID | 1522996445 / 3282335090 | 1523167382 / 2136289694 |
| SSH host Ed25519 fingerprint | SHA256:ioifx3HMumGkTOlZmUb/BtL0Wdsojt7kWNfyusvkWy8 | SHA256:mx6N2KtC6NBEQrd/q++Cr24lb4Js9awFI5Kliul5Qf8 |
| HTTPS SHA256 | 14:34:73:21:BB:B5:A1:58:B6:3F:B4:A0:C8:24:64:5B:4B:5A:F9:DC:D3:9B:62:E7:66:23:2F:AD:EB:D8:9F:65 | 3E:B7:2D:E1:E1:38:63:E6:B7:42:A2:87:5D:DD:CE:FD:2A:7C:85:BB:F7:54:98:0C:35:C7:7D:37:1F:5E:57:26 |
| Concurrent verification | 11 PASS / 0 FAIL / 1 SKIP | 13 PASS / 0 FAIL / 1 SKIP |

All forwards loopback-only. Independent Vagrant private key paths and distinct host keys/certificates. Both guests mounted shared downloads read-only (`vboxsf ro,relatime`); not host-enforced isolation. Both guest hostnames localhost.localdomain. Windows SYSTEM connections to both ports verified expected DB/PDB IDs and READ WRITE; candidate sentinel unchanged. Graceful halt of LAB-POC exit 0; candidate remained running on SSH 2200, final 13 PASS / 0 FAIL / 1 SKIP exit 0, clock 436.5 ms ±55.5 ms, same DB/PDB IDs and certificate. TCP probes confirmed 1523/8445/2222 closed and 1524/8446/2200 reachable.

Scope: coexistence across two provisioning revisions, not two clean v0.1.0 installations or sustained load. Saved-state collision is a real limitation, not resolved by the workaround. Recommend documenting for v0.1.0; persistent SSH port allocation and meaningful guest hostnames deferred for future VM management. No runtime implementation changes during RQ-03/04. Final release approval remains pending RQ-05/06.


## RQ-05R — final refinement qualification, 5 December 2026

Qualified implementation commit `0404c8b396d78787a15f8c191aa67230c1dbd24d`, tree `989c67f50fb0ae4a991ebdecb7801aca2ca94757`. Preserved locally as qualified-v0.1.0-refined. Baseline archive SHA256 CF2A7F2B85B74744D86D3D2FA330A8FFB4DAFCBE5D871B44FC5753560CCA9BBC.

DEMO-LAB-RVM: 8192 MB, 2 CPUs, hostname demo-lab-rvm resolved to 10.0.2.15, SSH 2225, database 1525, HTTPS 8447. FREE DBID 1523228079; FREEPDB1 DBID 1017831229. Original vendor configure script SHA256 e03c50b2cea5b73cab9749475eb14ece2d04e8f4128cb09504105b288fcba547 unchanged. Certificate SHA256 4D:41:4B:7B:BB:2C:71:11:68:70:F4:5D:CC:6D:08:50:B7:FF:68:ED:A8:33:A3:30:B6:F8:25:20:AD:64:52:36 unchanged.

| Test | Result |
|---|---|
| Clean database-only checkpoint and continuation | PASS; independent NETCA/DBCA, datapatch, native service and full stack |
| Consolidated verification | 13 PASS / 0 FAIL / 1 SKIP (HTTP disabled) |
| Credentials and persistent data | PASS; SYS, SYSTEM, PDBADMIN, APEX ADMIN and qualification schema access |
| Independent owner SSH | PASS; port 2225, sudo and local SYSDBA |
| Repeat provisioning | PASS; exit 0, 75.958 s, original credentials and sentinel preserved |
| Saved-state coexistence | PASS; earlier FVM SSH 2222, RVM SSH 2225, all five tested endpoints reachable |
| Clock recovery | PASS; 252.570 s lag reduced to -97.5 ms ±64.5 ms after consent-based recovery |
| Graceful halt / cold start | PASS; 21.876 s / 33.627 s; ORDS stopped first and started after DB readiness |
| Final preservation | PASS; DBIDs, certificate, vendor hash, sentinel and Windows HTTPS trust |

Sentinel ID 1, message `GP3 v0.1.0 - RQ-05R data preservation test`, timestamp 2026-12-05 05:24:38.934769000 unchanged. Final Windows curl without certificate bypass returned Oracle APEX Version: 26.2.

Two verification defects were corrected: the prepatched template has no explicit SQL patch registry rows despite datapatch reporting APPLY/SUCCESS; and APEX does not share the database version. Final assertion requires CATALOG and CATPROC at 23.26.4.0.0 with VALID status. No changes to NETCA/DBCA invocation were required. The first failed checkpoint was rebuilt once; the final assertion was verified on the completed stack without another rebuild.

Scope limitations: coexistence across revisions, not two refined clean builds or sustained load; SQLcl coexistence transcript connected to FVM twice, while independent RVM access and simultaneous TCP probes passed. Service invocation IDs were not captured immediately after repeat before cold restart. Owner SSH host fingerprint was accepted but not independently compared in this run. XDB local access was not independently queried. External occupied-port injection and final clean rebuild with the last assertion were not performed. Earlier qualification covers unchanged components. Guest Additions mismatch and guest-only read-only media protection remain accepted limitations. Clock correction causality versus autonomous chrony is not established. No further functional rebuilds proposed.

RQ-05R.1/.2/.4/.5 functionally accepted; .3 deferred. RQ-05R.6 documentation/history and RQ-05/06 final approval remain pending. This record does not authorise publication.
