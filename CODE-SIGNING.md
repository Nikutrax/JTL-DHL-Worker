# Code signing policy / Codesignierung

**Draft / Entwurf – 9 December 2026.** The SignPath Foundation application submitted on 8 December was declined on 9 December because the project has not yet established sufficient public trust and visibility. No Foundation certificate or signing access has been granted. Existing installers are unsigned.

## Intended signing provider

Future option: apply again to the SignPath Foundation when the project has sufficient independent references, sustained activity and community adoption. No paid subscription has been commissioned. GitHub MFA has been confirmed by the maintainer; SignPath MFA and role assignments remain to be confirmed before signing. See issue #31.

## Proposed team roles

| Role | Proposed member |
| --- | --- |
| Authors / committers | Frank Nikutta (NikuTRAX GmbH, repository maintainer) |
| Reviewers | Frank Nikutta |
| Signing approvers | Frank Nikutta |

The named maintainer must confirm these assignments and multi-factor authentication for GitHub and SignPath before signing starts. Additional contributors do not automatically receive signing approval rights. Changes from external contributors require maintainer review; review of build scripts and workflow changes is included.

## Interim unsigned distribution

An unsigned standard installer may be published only after explicit release approval, successful same-commit CI and final artifact verification. Clearly disclose the absence of an Authenticode publisher signature and possible Windows SmartScreen warnings. Publish SHA-256 checksums and the exact source commit; checksums do not authenticate the publisher. Do not instruct users to disable security policies. Do not distribute the bundled-renderer build. Signing is a future enhancement, not a mandatory v1.19 release gate.

## Future signed release procedure

- Build the standard installer from the exact committed public source using GitHub Actions. Require successful regression checks for that commit.
- Submit only the project's own installer for signing; do not separately sign upstream binaries with the project's signing subscription. The optional bundled-renderer build is not approved for distribution.
- Verify artifact identity, file metadata, product name and version; require explicit manual approval for every signing request.
- Verify the signed artifact's Authenticode signature, expected certificate identity and timestamp, then generate fresh SHA-256 checksums. Publish only verified artifacts with source-commit references and release notes.
- No signing credentials in source code, no unattended production signing or publication.

This policy must be approved and linked from the project homepage and relevant download/release pages before signed distribution. See [SignPath Foundation requirements](https://signpath.org/terms).

## Privacy

See [Privacy Policy](PRIVACY.md) for the application data flows and third-party services. The installer does not automatically activate shipping.

