# Increment 05 — HTTPS and permanent ORDS service

**Status:** Functionally qualified — 2026-12-02

Builds on qualified Increments 01–04. No new media or passwords. The named `services` provisioner generates a VM-local RSA certificate with localhost and 127.0.0.1 SANs, configures ORDS HTTPS on 8443, and enables the native systemd service. The existing certificate is verified and preserved; invalid or incomplete certificate sets require manual review. Private keys never leave the guest. HTTP uses 8080 when `network.httpEnabled` is true, otherwise the qualified ORDS 26.3 setting `standalone.http.port=-1` disables it. Host forwarding remains loopback-only. Changing HTTP forwarding also requires `vagrant reload --no-provision`.

The service requires and starts after Oracle Database; shutdown ordering is reversed. Unchanged repeat provisioning does not restart a running service. Changed settings require a service restart. The services marker records the last successful readiness check, not continuous health. Failed service configuration can be retried; incomplete certificates are not silently replaced.

## Acceptance

From the repository root, with the existing VM running and no manually started ORDS:

```powershell
vagrant validate
git diff --check
vagrant provision --provision-with services
vagrant provision --provision-with services-smoke,ords-smoke,apex-smoke
```

The smoke tests now target the permanent service and do not start or stop ORDS. TLS validation uses the guest certificate, not insecure curl flags. APEX requests retain cookies in memory and verify login forms, not authentication.

```powershell
Unblock-File .\scripts\Export-Certificate.ps1
.\scripts\Export-Certificate.ps1 -Trust
```

Only unblock trusted downloaded scripts. Compare the displayed SHA256 with the provisioner output before explicitly consenting to CurrentUser Root trust. The helper exports only the public certificate in DER format under the ignored certificates directory, using its thumbprint as filename. Trust is optional and affects the Windows user account; the helper prints the exact removal command. Never distribute private keys or trust unknown certificates.

For the current POC, open https://localhost:8445/ords/apex_admin and https://localhost:8445/ords/apex. Use the configured host HTTPS port for other instances. Confirm trusted HTTPS and ADMIN authentication using the existing password.

```powershell
vagrant provision --provision-with services
vagrant provision --provision-with services-smoke,ords-smoke,apex-smoke
```

Compare certificate fingerprints and ORDS process start time before and after repeat provisioning. Test dependency and cold boot once in final Increment 06 regression; optional HTTP enabled mode also needs runtime qualification. Certificate renewal, cloning identity, and automatic GP3 trust management are deferred. No claim of production TLS suitability.

If the browser continues to display a Not secure warning after importing the VM certificate, open a fresh InPrivate or Incognito browser window to verify the trust relationship. Existing browser sessions may retain an earlier certificate error state.


## Qualification results — 2026-12-02

All four stages of the streamlined, risk-based acceptance process have passed.

### Automated service provisioning

- Successfully generated a VM-local self-signed HTTPS certificate.
- Configured ORDS HTTPS on guest port 8443.
- Disabled HTTP in accordance with the VM configuration.
- Installed, enabled and started the permanent ORDS systemd service.
- Verified Oracle Database readiness before ORDS startup.
- Provisioning completed successfully.

### Windows certificate trust

- Successfully exported the public certificate using the PowerShell certificate helper.
- Verified matching SHA256 certificate fingerprints.
- Imported the certificate into the Windows CurrentUser Root trust store with explicit user consent.
- Verified HTTPS connectivity using Windows curl with Schannel, without bypassing certificate validation.
- Successfully rendered both APEX sign-in pages.
- Successfully authenticated to APEX Administration Services.

An existing browser session initially retained a Not secure indicator after certificate import. Opening a fresh Edge InPrivate window confirmed trusted HTTPS connectivity.

### Repeat provisioning

Repeat provisioning completed successfully without regenerating the certificate or restarting ORDS.

The certificate fingerprint, ORDS process ID, service invocation ID and service activation timestamp remained unchanged.

### Final smoke-test results

| Verification | Result |
|---|---|
| Database and ORDS services enabled and active | PASS |
| HTTPS certificate validation | PASS |
| HTTP disabled | PASS |
| ORDS endpoint and connection pool | PASS |
| APEX static resources — version 26.2 | PASS |
| Administration Services sign-in page | PASS |
| Workspace sign-in page | PASS |
| Repeat provisioning exit code | 0 |
| Combined smoke-test exit code | 0 |

### Deferred qualification

Optional HTTP-enabled configuration, complete unattended installation, automatic service startup and graceful shutdown regression testing will be qualified during Increment 06.

Increment 05 is functionally qualified.