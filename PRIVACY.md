# Privacy Policy / Datenschutzhinweise zur Software

**Draft / Entwurf – 8 December 2026.** Scope: JTL Shipping Worker v1.19 development version. Review by NikuTRAX GmbH is pending. This document describes the intended application data flows; it is not a substitute for the operator's own customer-facing privacy information.

## Local operation and network communication

JTL Shipping Worker is designed for operator-managed Windows installations. The setup creates program files and, if selected, local configuration and Windows integration. Shipping remains disabled until explicitly configured and activated. The project is designed without a central NikuTRAX shipping or analytics service.

The application handles information provided by the operator to perform requested functions:

- Shipment CSV files, sender and recipient details, shipment references, tracking numbers, label PDFs and booking state.
- Carrier credentials and authentication tokens required for configured carrier APIs. Supported credential setup uses Windows DPAPI for protected local storage; not every configuration or runtime file is encrypted.
- Local logs, printer names, client IDs, computer names and timestamps for operational diagnosis. Shared print queues and heartbeat files are stored on the operator-selected network share when enabled.
- Optional OTTO hybrid processing can connect to an explicitly configured JTL database.

When the operator enables a carrier function, necessary authentication and shipment information is transmitted to the configured carrier service. Recipient email and phone transmission are disabled by default in the sample DHL configuration. Once automation is explicitly enabled, configured processing can run without individual prompts. GLS and Hermes production activation are not approved in this development version.

The standard setup can invoke WinGet to obtain SumatraPDF only on explicit selection. Windows, WinGet, the PDF renderer and any selected network printer or share may have separate network behavior and privacy settings. The standard setup does not bundle SumatraPDF. The local mock tests use synthetic data.

## Storage, retention and sharing

The operator selects storage paths and controls access, backups and retention of shipment files, configurations, print queues and logs. Program retirement does not automatically delete business data or credentials. Certain agent status files have limited automatic cleanup; this is not a general deletion policy for shipping data.

Do not upload real customer files, shipping labels, credentials or raw logs to public issues. Diagnostic exports should be checked before voluntary sharing. The operator is responsible for a lawful basis, appropriate retention, access controls and notices to affected individuals for the operator's shipment processing.

## Third-party services

The applicable provider terms and privacy notices depend on the enabled service and the operator's contract. Reference information:

- [DHL privacy information](https://ssp.cedi.prod.dhl.de/datenschutz)
- [GLS Germany privacy information](https://www.gls-pakete.de/downloads/Datenschutzerkl%C3%A4rung_GLS_Germany_DE_Release15102025.pdf)
- [Hermes postal services privacy information](https://www.myhermes.de/datenschutz/postdienstleistungen/)
- [SumatraPDF privacy policy](https://www.sumatrapdfreader.org/docs/Privacy-policy)
- [WinGet information and privacy statement links](https://learn.microsoft.com/en-us/windows/package-manager/winget/info)
- [GitHub general privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement)

The GitHub repository and download platform are separate services; downloading software, opening issues and using GitHub are subject to GitHub's privacy information.

## Contact

Project maintainer: NikuTRAX GmbH. For confidential security or privacy concerns contact the maintainer privately as described in [SECURITY.md](SECURITY.md), not through a public issue containing personal information. Operator-specific data protection inquiries should be addressed to the responsible operator and, where applicable, the relevant service provider.

Before adopting this document as the final published privacy policy, the maintainer must confirm the actual release's network behavior, the applicable provider notices and an appropriate direct contact channel.
