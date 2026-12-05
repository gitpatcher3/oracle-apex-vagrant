# Increment 08 — VM Clock Synchronisation and Resume Recovery

Status: functionally qualified on LAB-POC — 3 December 2026. Remaining failure paths and platform risks are documented below.

## Policy

CheckTime v0.2 remains unchanged. SyncTime uses its exit codes (0 pass, 1 error, 2 outside tolerance, 3 inconclusive). An inconclusive measurement is retried once. On a confirmed mismatch, display guest chrony and Windows diagnostics and obtain five external NTP samples from time.cloudflare.com. Reject missing or inconsistent samples (spread above 0.5 seconds). A median absolute host offset above two seconds permits an explicit Windows resync offer. Recheck after any host correction. Guest recovery is offered only when external samples place the host within two seconds of NTP and a mismatch remains. This is evidence, not proof of absolute clock accuracy; one external server and asymmetric network delays are limitations.

Guest recovery requests a fresh chrony burst and arms a step for the next update, rather than immediately stepping from stale tracking data. The guest command is limited to 75 seconds, followed by at most three independent measurements and a final check if necessary. A pending chrony step can survive a failed burst; the existing makestep policy already permits automatic steps. No direct date setting, service restart, VM start or database shutdown is performed. Stop active work before consent. Windows elevation and native Vagrant/SSH/NTP invocation are not subject to an overall wall-clock deadline. NonInteractive never authorises changes. Test-VM continues independent tests after a clock failure.

## Qualification

1. Review Git diff, unblock trusted scripts if needed, run `vagrant validate`.
2. On a synchronised VM run `.\tools\SyncTime.ps1 -NonInteractive`; expect exit 0.
3. Suspend/resume naturally (do not deliberately change a running database clock). If a mismatch remains, run SyncTime non-interactively; expect no changes and nonzero exit unless natural recovery occurs.
4. Run SyncTime interactively, decline recovery, verify no requested change. If mismatch persists, rerun and consent after stopping active work. Inspect chrony output and independent final measurement. A failed recovery must not be reported as PASS unless measurement passes.
5. Run `.\scripts\Test-VM.ps1 -NonInteractive`; expect 11 PASS, HTTP SKIP, exit 0 after recovery. Verify failure reporting when clock remains incorrect.
6. Windows correction, unavailable NTP, denied elevation and failed guest recovery require separate qualification. Do not intentionally skew a shared Windows host.

No manifest or installation provisioner changes. No automatic correction in GP3 mode; future explicit authorisation interface deferred. PowerShell runtime and guest chrony recovery have been qualified on Windows/OL10; remaining branches are listed below.


## Qualification results — 3 December 2026

- Normal synchronised operation: PASS, offset 1.527 seconds ±0.068 seconds, exit 0.
- Initial resume recovery: detected approximately 390 seconds of guest lag. The original nested double quotes in the PowerShell native Vagrant invocation caused `makestep` to be interpreted as a machine name. No recovery command executed. The recovery-fix archive replaces the invocation with an explicit `default` machine and a remote command using single quotes around the bash command. The corrected invocation was runtime-qualified.
- Interactive guest recovery: explicit consent obtained; chrony commands returned exit 0. The first independent measurement captured a clock step between samples four and five. The second measurement passed at 1.4905 seconds ±0.1025 seconds, exit 0. Reported measurement midpoints were 9.592 seconds apart; total recovery duration and acceleration relative to natural recovery were not established.
- Consolidated non-interactive verification: 11 PASS, 0 FAIL, 1 intentional HTTP SKIP, exit 0.
- Non-interactive mismatch: approximately 327.45 seconds of guest lag; external host NTP offset approximately 1.576 seconds in magnitude. No prompt or correction initiated by the utility; independent recheck failed as expected, exit 2. Natural chrony correction remains possible.
- Read-only downloads mount: `findmnt -no SOURCE,FSTYPE,OPTIONS /downloads` reported two `downloads vboxsf ro,relatime` entries. Effective guest mounts are read-only; the VirtualBox mapping itself is writable, so this is not a host-enforced security boundary.

## VirtualBox lifecycle incident

During a second interactive recovery attempt following suspend/resume, the VM entered the aborted state before Vagrant could execute the recovery command. Subsequent CheckTime invocation reported that SSH configuration was unavailable. The VirtualBox log showed a successful transition to RUNNING, NAT link up and a Time Manager catch-up abandonment at approximately 60 seconds of lag, then ended abruptly. The root cause is unresolved; the log does not establish that clock recovery caused the abort. Guest Additions 6.0.0 versus host VirtualBox 7.1 remains a known mismatch, not an established cause.

Recovery using `vagrant up --provider=virtualbox --no-provision` succeeded. Final consolidated verification again returned 11 PASS, 0 FAIL, 1 intentional HTTP SKIP, exit 0. Database and ORDS readiness were restored; record-level data preservation was not independently tested in this incident.

Prefer `vagrant halt` for routine shutdown. After suspend/resume, verify clocks before active database work. If aborted, capture VirtualBox logs and attempt a non-provisioning restart before considering destructive recovery.

## Deferred qualification and limitations

- Windows clock correction/elevation, declined interactive consent, unavailable or inconsistent external NTP, inconclusive measurements and actual guest chrony command failure remain unqualified runtime branches.
- Chrony waitsync can report success before independent measurement passes. CheckTime selects the lowest-round-trip sample, which may precede a clock step during sampling; retries accommodated this in the observed test.
- No overall native process deadline; a failed burst can leave a next-update step armed. Non-interactive mode does not initiate correction but does not disable normal chrony behaviour.
- VirtualBox abort root cause and repeat suspend/resume reliability remain unresolved platform risks. No Guest Additions upgrade was attempted.
- Subsequent clean-build regression and targeted refinement qualification passed; release preparation remains pending. No additional implementation changes are required for this closeout.
