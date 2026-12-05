# Oracle APEX Vagrant — Release Candidate Refinements

**Release:** v0.1.0  
**Stage:** RQ-05R  
**Date:** 5 December 2026  
**Status:** Agreed scope; implementation and qualification pending

## 1. Purpose

Resolve the Oracle configuration script licensing concern and address selected VM identity and networking issues before public release. Retain existing qualification evidence for unaffected functionality. This is a controlled refinement, not a restart of Increments 01–08.

## 2. Preserved baseline

The independently qualified candidate is commit `4807fd7` (RQ-03/RQ-04), preserved locally as `qualified-v0.1.0-candidate`. The earlier increments baseline remains `qualified-increments-01-08` at `0309dc1`.

| Checkout | Branch / baseline | VM |
|---|---|---|
| oracle-apex-vagrant | incremental-build; switch to qualified-increments-01-08 before provisioning its existing VM | MAXT-LAB-POC |
| oracle-apex-vagrant-rq | Original qualified candidate | DEMO-LAB-FVM |
| oracle-apex-vagrant-refinements | release-refinements | DEMO-LAB-RVM (planned) |

All checkouts are under `C:\GitRepos\VAGRANT`. The refinement checkout uses `https://github.com/gitpatcher3/oracle-apex-vagrant.git` as origin. DEMO-LAB-FVM has been gracefully halted. Retain existing VMs and their local state; no additional VirtualBox snapshot is required. Reuse the existing shared installation media cache.

## 3. Agreed scope

| Ref | Refinement | Decision |
|---|---|---|
| R1 | Independent Oracle database configuration | Include |
| R2 | Configurable persistent host SSH port | Include |
| R3 | Meaningful guest hostname | Include |
| R4 | Hypervisor-enforced read-only media | Investigate; include only if straightforward |
| R5 | Additional clock recovery robustness | Defer |
| R6 | Previously accepted limitations | No change |

### R1 — Database configuration

The installed RPM licence is Oracle Free Use Terms and Conditions, dated 8 October 2018. It restricts modification of supplied source unless separate terms permit it. No applicable separate permission has been identified for the configuration script. Both root and Oracle-user execution paths contain unquoted command-string arguments. The existing workaround is technically qualified but raises a licensing concern.

Implement independently authored orchestration around the installed NETCA and DBCA interfaces. Leave the vendor configuration script untouched; do not distribute Oracle source or binaries. Retain existing RPM installation, state guards, credential handling, native systemd services, readiness checks and datapatch verification wherever possible. Remove obsolete workaround dependencies from new installations and review legacy backup handling without silently altering existing databases.

Use the Oracle-supplied FREE_Database.dbc template and postdb_creation.sql unchanged. The template specifies SGA 1536 MB and PGA 512 MB; initially retain these defaults and verify the actual result. The post-creation script sets XDB listener local access and saves FREEPDB1 state. Verify both outcomes. Preserve FREE/FREEPDB1, AL32UTF8, LISTENER on guest port 1521, and disabled TDE. Use direct argument passing rather than shell command strings. Exact utility arguments and secure non-interactive password input remain to be qualified; avoid credentials in process arguments. Do not assume undocumented switches are required.

### R2 — SSH port

Guest port remains 22. Introduce an explicit host SSH port, loopback-only, with collision validation against other enabled forwarded ports and no silent reassignment when explicitly configured. Define compatibility behaviour for existing configurations during implementation. The observed saved-state collision between the POC and FVM is the motivating defect.

### R3 — Hostname

Establish a valid, meaningful hostname derived from VM identity before Oracle installation. Verify local name resolution and listener connectivity. Do not silently rename existing provisioned databases.

### R4 — Media mapping

Current guest mount is read-only, but VirtualBox reports a writable underlying mapping. Investigate provider-level read-only enforcement. Retain the existing documented limitation if no straightforward reliable solution is available.

## 4. Refinement VM

| Property | Value |
|---|---|
| Organisation | DEMO |
| System | LAB |
| Database | RVM |
| VM name | LAB-RVM |
| VirtualBox name | DEMO-LAB-RVM |
| Linux hostname | demo-lab-rvm |
| Host SSH | 2225 |
| Host database | 1525 |
| Host HTTPS | 8447 |
| Memory | 8192 MB |
| CPUs | 2 |
| HTTP enabled | false |

Verify host port availability and resources before creation. Do not start the new VM until the refined installation implementation is ready. No need to run all three VMs concurrently.

## 5. Implementation order

1. Configuration validation and deterministic SSH forwarding.
2. Guest hostname before database installation.
3. Read-only media investigation.
4. Independent NETCA/DBCA configuration and removal of obsolete workaround dependencies.
5. Targeted qualification.
6. Documentation closeout and optional history consolidation.

## 6. Targeted qualification

Previously qualified functionality retains its status unless a change materially affects it. Aim for one successful clean full build, followed by targeted checks and consolidated smoke verification. Additional builds are required only where defects or changes invalidate installation evidence.

| Test | Acceptance |
|---|---|
| RQ-R01 | Changed source syntax and configuration validation; affected negative cases |
| RQ-R02 | One clean automated installation |
| RQ-R03 | Database identity, version, character set, memory, PDB state, listener, authentication, post-creation effects and patch registry; inspect new credential-handling artefacts |
| RQ-R04 | Installed Oracle configuration script remains unmodified, verified against RPM metadata or original media |
| RQ-R05 | Expected hostname, local resolution and database connectivity |
| RQ-R06 | Explicit SSH port, loopback binding, collision rejection and owner-key connection |
| RQ-R07 | Saved-state resume with another VM running on a distinct SSH port |
| RQ-R08 | Consolidated Test-VM.ps1 passes, with expected policy skips |
| RQ-R09 | Repeat provisioning preserves database identity, test data, credentials and certificate |
| RQ-R10 | One graceful halt and restart; database and ORDS ready afterwards |

Add a provider-level read-only mapping test only if R4 is implemented. Record actual results and deviations; do not mark planned tests as passed.

Do not repeat individual SQLcl, ORDS, APEX, certificate trust, console recovery, clock recovery, credential mode or unrelated negative tests unless changes or smoke failures warrant them. Retain prior qualification evidence. Do not repeat the comprehensive historical sensitive-material audit; review new changes as part of normal commit discipline and retain the final source-only distribution check.

## 7. Git and release closeout

Implement on `release-refinements`, preserving the original qualified candidate. After successful qualification, optionally rewrite `incremental-build` to incorporate changes into the logical increment ordering. Keep preservation references local. Verify exact source-tree equivalence between the tested refinement commit and the consolidated commit; history-only changes do not require another VM build. Review repository integrity and publication refs, without repeating the comprehensive sensitive-material audit. Do not publish private baseline or draft refs.

Update affected increment documentation, README, third-party notices and release qualification record after implementation. Complete outstanding RQ-05 distribution and documentation work, then obtain explicit RQ-06 release approval. Keep the GitHub repository private until approval.

## 8. Open decisions and limitations

- Exact NETCA/DBCA invocation and secure password input are not yet qualified.
- Provider-level read-only mapping remains an investigation.
- Existing configuration compatibility and legacy workaround cleanup require implementation decisions.
- Independent orchestration reduces the identified licensing concern but is not a formal legal determination.
- Existing accepted limitations remain unchanged unless affected by these refinements.
