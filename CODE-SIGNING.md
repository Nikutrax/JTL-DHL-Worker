# Code signing policy / Codesignierung

**Draft / Entwurf – 8 December 2026.** The application for SignPath Foundation was submitted on 8 December 2026. Acceptance, signing access and the first signed binary have not been confirmed. Existing installers are unsigned.

## Intended signing provider

Subject to acceptance: Free code signing provided by SignPath.io, certificate by SignPath Foundation. This is the intended future arrangement, not a claim that the project currently has a certificate.

## Proposed team roles

| Role | Proposed member |
| --- | --- |
| Authors / committers | Frank Nikutta (NikuTRAX GmbH, repository maintainer) |
| Reviewers | Frank Nikutta |
| Signing approvers | Frank Nikutta |

The named maintainer must confirm these assignments and multi-factor authentication for GitHub and SignPath before signing starts. Additional contributors do not automatically receive signing approval rights. Changes from external contributors require maintainer review; review of build scripts and workflow changes is included.

## Release procedure

- Build the standard installer from the exact committed public source using GitHub Actions. Require successful regression checks for that commit.
- Submit only the project's own installer for signing; do not separately sign upstream binaries with the project's signing subscription. The optional bundled-renderer build is not approved for distribution.
- Verify artifact identity, file metadata, product name and version; require explicit manual approval for every signing request.
- Verify the signed artifact's Authenticode signature, expected certificate identity and timestamp, then generate fresh SHA-256 checksums. Publish only verified artifacts with source-commit references and release notes.
- No signing credentials in source code, no unattended production signing or publication.

This policy must be approved and linked from the project homepage and relevant download/release pages before signed distribution. See [SignPath Foundation requirements](https://signpath.org/terms).

## Privacy

See [Privacy Policy](PRIVACY.md) for the application data flows and third-party services. The installer does not automatically activate shipping.

