# Increment 02 — Automated Oracle Database Installation

Final implementation: independently authored orchestration using installed NETCA and DBCA, qualified on DEMO-LAB-RVM on 5 December 2026. See [release qualification](Release-Qualification-v0.1.0.md) for historical and final evidence.

## Installation

Use a dedicated fresh project with the pinned OL10 box and media. Prefer `scripts/Install-VM.ps1 -DatabaseOnly` for a staged checkpoint, or the normal full installer. The individual Install-Database.ps1 helper is also available after OS preparation. SYS, SYSTEM and PDBADMIN share the initial GP3_DB_PASSWORD. The project retains its 12–30 character password policy (letter first, upper/lower/digit, letters/digits/underscore/exclamation only). Avoid debug logs and command-line passwords.

The provisioner verifies the RPM checksum, exact installed identity (oracle-ai-database-free-26ai-23.26.4-1.x86_64, without el10), and original vendor configure script SHA256. It never invokes or modifies that script. NETCA and DBCA run as oracle using argument arrays, installed netca_typ.rsp, FREE_Database.dbc and postdb_creation.sql without modification. DBCA receives three passwords through stdin, not arguments or a persistent response file. FREE/FREEPDB1, AL32UTF8, no TDE, listener 1521 and template memory defaults are used. DBCA skips datapatch; the installer runs datapatch -prereq and -verbose explicitly.

The qualified prepatched template reports SQL RU APPLY/SUCCESS through datapatch even though DBA_REGISTRY_SQLPATCH is empty. Do not force a patch solely because the view is empty. Verification checks instance version 23.26.4.0.0, CATALOG and CATPROC at that version with VALID status, general registry validity (VALID or OPTION OFF), and character set in FREEPDB1. APEX has an independent version check. This is pinned-release verification, not a general patch compliance audit.

Native systemd lifecycle scripts start the listener and database, wait for FREEPDB1 readiness, and shut down the database before the listener. Initial creation processes are stopped before native service registration. The persistent oracle login environment is installed. PMON and listener cgroups are verified. ORDS later depends on database readiness.

## State and recovery

Root-only /var/lib/gitpatcher/database holds lock, in-progress/complete markers and netca.log/configure.log. Logs may contain sensitive data; do not publish raw logs. An incomplete marker blocks automatic retries. Existing unowned databases and service drift are refused. A completed installation verifies without recreation or password reset; `vagrant provision --provision-with database` needs no password. Never delete markers or database files blindly. No migration from older development revisions is supplied.

## Qualification

Clean database-only checkpoint, native service, saved PDB state, listener, DB/PDB identities, original SYS/SYSTEM/PDBADMIN authentication, vendor hash and credential-free repeat passed. Full stack installation and repeat passed after correcting the version assertion to allow independently versioned components. Graceful shutdown and cold restart preserved database IDs, sentinel and certificate. The final assertion was verified on the completed stack, not another clean rebuild. Failure injection and general partial-install recovery remain outside scope.
