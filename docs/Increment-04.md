# Increment 04 — APEX installation and ORDS integration

**Status:** Functionally qualified — 2026-12-02

Requires completed database, SQLcl and ORDS provisioners. Uses the pinned English APEX 26.2 archive from the read-only Downloads cache. No changes to the manifest, database lifecycle or host port mappings.

## Installation

From the repository root in Windows PowerShell:

```powershell
git diff --check
vagrant validate
.\scripts\Install-Apex.ps1
```

If blocked by RemoteSigned, review and unblock the downloaded helper with `Unblock-File -Path .\scripts\Install-Apex.ps1`. Do not change execution policy. The helper prompts for APEX_PUBLIC_USER, APEX_REST_PUBLIC_USER and INTERNAL ADMIN passwords. Direct Vagrant invocation accepts GP3_APEX_PUBLIC_PASSWORD, GP3_APEX_REST_PASSWORD and GP3_APEX_ADMIN_PASSWORD. Each uses the existing 12–30 character policy (letter first, upper/lower/digit, only letters, digits, underscore and exclamation). Local SYSDBA authentication requires no SYS password. Secrets are temporary environment values, not a vault; do not enable shell tracing or publish logs.

The provisioner verifies the media, extracts as oracle, selects FREEPDB1 explicitly and invokes the supplied apxsilentins.sql with SYSAUX SYSAUX TEMP /i/ and the three passwords via SQLcl stdin. The vendor script sets ADMIN email to admin@example.com and enables outbound APEX network access to wildcard hosts; this is a development VM policy, not production hardening. Expect about 20 minutes. Output is restricted under /var/lib/gitpatcher/apex/install.log; vendor spool logs reside in /opt/oracle/apex. ORDS is configured with proxied gateway and static path /opt/oracle/apex/images, context /i. No permanent ORDS service is installed.

## Acceptance

```powershell
Remove-Item Env:\GP3_APEX_PUBLIC_PASSWORD, Env:\GP3_APEX_REST_PASSWORD, Env:\GP3_APEX_ADMIN_PASSWORD -ErrorAction SilentlyContinue
vagrant provision --provision-with apex,apex-smoke
echo "Acceptance exit code: $LASTEXITCODE"
```

Repeat provisioning checks registry version/status, invalid objects, open runtime accounts, proxy grants and persisted ORDS XML settings without resetting passwords or reinstalling. The explicitly invoked smoke test starts a transient loopback HTTP service, checks the static version and both sign-in pages, and stops the service. It does not authenticate ADMIN; browser login is deferred to Increment 05 when permanent HTTPS is available. The XML layout and sign-in page text checks are implementation assumptions requiring runtime confirmation. No destructive rebuild until Increment 06.

## Recovery

Root-only state directory /var/lib/gitpatcher/apex contains lock, in-progress or complete and restricted install.log. An incomplete installation or unmanaged APEX directory/accounts blocks automatic retry. Do not delete the marker or rerun the vendor installer without inspecting the database and ORDS configuration. If installation succeeded but verification failed, diagnose the verification before deciding on controlled recovery. Run provisioning serially; do not run the smoke service concurrently with installation. The temporary HTTP service must not conflict with an existing listener on 8080.

## Qualification results — 2026-12-02

All four stages of the streamlined, risk-based acceptance process have passed.

### Automated installation

- APEX 26.2 English installation media checksum verified.
- Unattended installation into FREEPDB1 completed successfully.
- APEX 26.2.0 registered with status VALID.
- APEX runtime accounts and ORDS proxy configuration verified.
- ORDS PL/SQL gateway mode configured as proxied.
- APEX static resources configured under `/opt/oracle/apex/images`, using the `/i` context.
- Installation exit code: 0.

The installation took approximately 20 minutes of active execution. The reported elapsed time of 40,097 seconds included an overnight VM saved-state suspension and is not representative of the actual installation duration.

### Repeat provisioning

Credential-free repeat provisioning completed successfully.

The existing APEX installation was verified and preserved without reinstallation or password changes.

### Smoke-test correction

The initial APEX smoke test failed because curl followed HTTP redirects without retaining APEX session cookies.

Browser testing confirmed that the APEX sign-in pages were being rendered correctly. Independent curl testing confirmed that enabling the cookie engine resolved the redirect loop.

The smoke test was corrected to:

- Retain session cookies during HTTP redirect processing without persisting them.
- Separate ORDS startup readiness from APEX page verification.
- Validate specific Administration Services login-form markers.
- Validate the Workspace sign-in page, including the password field.
- Report individual endpoint results and meaningful curl errors.
- Automatically stop the temporary ORDS service.

### Final smoke-test results

| Verification | Result |
|---|---|
| APEX static resources — version 26.2 | PASS |
| Administration Services sign-in page | PASS |
| Workspace sign-in page | PASS |
| Smoke-test exit code | 0 |

### Deferred qualification

Authenticated browser testing through the permanent HTTPS service will be performed during Increment 05.

Complete unattended installation, consolidated smoke testing and clean-build regression testing will be performed during Increment 06.

Increment 04 is functionally qualified.
