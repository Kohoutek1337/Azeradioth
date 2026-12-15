# Code signing policy

Free code signing provided by [SignPath.io](https://about.signpath.io), certificate by [SignPath Foundation](https://signpath.org).
*(Applied for; until the project is accepted, releases are unsigned. Every release comes with SHA-256 checksums and a GitHub build attestation.)*

## What is signed

Only the Windows program **AzeradiothHelper.exe**, built by this project from this repository. The WoW addon is Lua source code and is not signed. No third-party programs are signed with this certificate.

## How releases are built

- Every release is built by GitHub Actions on GitHub-hosted runners from the public source in [Kohoutek1337/Azeradioth](https://github.com/Kohoutek1337/Azeradioth) ([release workflow](.github/workflows/release.yml)). Nothing is built or signed on a personal computer.
- The program's metadata is set in [helper/app.rc](helper/app.rc) from the single [VERSION](VERSION) file: product name **Azeradioth**, file description *Azeradioth Helper for WoW Forever*, the same product version in every file of a release.
- Each release is signed only after a **manual approval** of the signing request by an approver (below).
- Every release also publishes `SHA256SUMS.txt` and a build provenance attestation, so anyone can check that a download is exactly what the workflow built.

## Team roles

| Role | Members |
| --- | --- |
| Committers and reviewers | [Kohoutek1337](https://github.com/Kohoutek1337) |
| Approvers | [Kohoutek1337](https://github.com/Kohoutek1337) |

Changes by anyone outside the team come in as pull requests and are reviewed by a reviewer before they are merged. All team members use multi-factor authentication for GitHub and SignPath.

## What the program does to your system

- It installs itself into `%LOCALAPPDATA%\Azeradioth` and adds one autostart entry (`HKCU\...\Run\AzeradiothHelper`). Both are shown when it is installed; the autostart can be switched off in the tray menu.
- It can be removed completely from its tray menu (More > Uninstall helper) or with `AzeradiothHelper.exe --uninstall`.

## Privacy

This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it, with one exception that is shown at installation and can be switched off: it checks GitHub for its own updates, at most once a day. See the [privacy policy](PRIVACY.md).
