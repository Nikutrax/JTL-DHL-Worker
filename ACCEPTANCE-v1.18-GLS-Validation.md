# JTL Shipping Worker v1.18
## GLS Sandbox Validation - Technical Acceptance

Date: 2026-12-07
Branch: feature/v1.18-multicarrier-integration
Status: Local technical acceptance passed

## Regression results

| Test category | Result |
| --- | --- |
| PowerShell syntax | 69/69 |
| Functional regression groups | 19/19 |
| GLS safety guards | 16/16 |
| GLS simulated API responses | 8/8 |
| GLS startup and isolation | 22/22 |
| GLS station address guard | 8/8 |
| GLS end-to-end simulation | 4/4 |
| Mock HTTP and CSV regression | 4/4 |
| Repeated CSV stability test | 3/3 |
| GUI and installation regression | 4/4 |

All listed tests passed.
Test categories overlap.

## Implemented features

- Dedicated GLS sandbox validation.
- Synthetic shipment data only.
- OAuth2 authentication.
- Windows DPAPI credential protection.
- Explicit validation opt-in.
- Compatibility launcher support.
- DHL station address protection.
- Installer integration.
- Automated regression tests.

## Configuration

Environment: Sandbox
ProductionEnabled: false
AutoProductionEnabled: false
GlsSandboxValidationEnabled: true
GlsSandboxContactID: assigned GLS sandbox ContactID
GlsSandboxTemplateSet: confirmed GLS sandbox template
GlsSandboxCredentialFile: gls-sandbox-credentials.json

GLS validation is disabled by default.

## Validation command

    powershell.exe -NoProfile -File ".\JTL-Shipping-Worker.ps1" -ConfigPath ".\config.json" -GlsSandboxValidationOnly -ValidateOnly -SpecificFile "GLS-SANDBOX-TEST.csv"

Use a separate sandbox configuration.
The CSV name is a fixed synthetic test marker.
No physical CSV file is required.

## Safety restrictions

- No GLS shipment booking.
- No GLS production dispatch.
- No automatic GLS processing.
- No real JTL export file processing.
- No DHL runtime directory access in GLS mode.
- No DHL worker locks or logs in GLS mode.
- No automatic carrier fallback.
- No runtime credentials in the installer.

## Outstanding acceptance

- Real GLS sandbox credentials.
- GLS ContactID and template confirmation.
- Resolution of the previously observed HTTP 401.
- Real GLS sandbox API validation.
- GitHub CI acceptance.
- Separate approval before enabling GLS booking.

Simulated HTTP tests do not establish real API access.

## Production protection

Existing production installation unchanged.
Existing published releases unchanged.
No production deployment performed.

## Conclusion

Local technical regression passed.
Ready for repository integration.
External GLS sandbox acceptance remains pending.
GLS production booking is not approved.
