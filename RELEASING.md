# BloodDrop Community releases

The [quickstart](QUICKSTART.md) becomes `README.md` in every desktop kit. Phones and tablets use the same responsive browser app through a trusted HTTPS origin. There is no native iOS or Android package.

## Platforms

| Runner | Download | Included programs |
| --- | --- | --- |
| Ubuntu 26.04 x64 | `BloodDrop-Linux-x86_64.tar.gz` | Desktop server, Linux Inbox, x86-64 installer and phone page |
| Ubuntu 26.04 ARM64 | `BloodDrop-Linux-arm64.tar.gz` | Desktop server, Linux Inbox and phone page |
| Windows 2025 x64 | `BloodDrop-Windows-x64.zip` | Desktop server |
| macOS 15 ARM64 | `BloodDrop-macOS-arm64.tar.gz` | Desktop server |

All four include the same browser page and all licenses and artwork notices. Windows needs the Visual C++ x64 runtime. The Linux x86-64 Inbox requires compatible OpenSSL 3.5 shared libraries; the Linux ARM64 Inbox statically links OpenSSL 3.5, zlib and zstd and runs on stock Ubuntu 24.04 ARM64. The ARM64 kit carries the receiver's additional notices in `inbox-licenses/` ([packaging](apps/blooddrop/inbox/packaging/README.md)). On Linux ARM64 use `./blooddrop-inbox` directly. The separate `install.sh` only accepts Linux x86-64. The Linux desktop kits bundle Inbox without a Docker image. Building and distributing a container still requires the separate [Docker recipe](apps/blooddrop/docker/README.md) and runtime license review.

## Checks and review

The [Community workflow](https://github.com/Solvely-Colin/blooddrop/blob/main/.github/workflows/community.yml) uses the pinned compiler archives for Blood 0.0.25 and checks their SHA-256 before use. The reference Linux x64 compiler requires x86-64-v3. The outputs use `BLOOD_CPU=generic`. See the matching tag's `BUILD.md` for the pinned workspace, test scope, full build and installer notices.

Linux x64 builds `blooddrop.community.main` and renders `index.html` once. The other runners use that exact page. Linux runners test the full app and build the receiver. A separate `ubuntu-24.04-arm` job packages the static-OpenSSL ARM64 Inbox through the ELF regression gate; the Linux ARM64 kit uses that verified receiver and its `inbox-licenses/`. Windows and macOS test and build the native signaling package without Linux-only receiver dependencies. Each runner starts its packaged loopback server and verifies the served page bytes and content security header. These checks do not exercise physical devices or substitute for a transfer test.

Pull requests, main pushes and version tags cannot write releases. The intermediate browser artifact expires after one day. On main and tag builds, review the platform packages in the Actions run within five days. Extract the Actions download to find the actual kit and its outer checksum. A pull request does not upload the native kits.

## Prepare a release draft

1. Review the tracked Community overlay and confirm the [security policy](SECURITY.md), license and notices. Keep private operations, keys and binaries out of Git. Protect main and restrict version-tag creation, updates and deletion to release maintainers using GitHub repository rules. Workflow checks cannot set those permissions.
2. Check that the Linux receiver version matches the intended tag without its leading `v`. Require all four runners to pass. Review the desktop and phone UI locally before publication.
3. Run the workflow manually against an existing approved `vMAJOR.MINOR.PATCH` tag on main. Set `RELEASE_TAG` to the exact tag and run `gh workflow run community.yml --ref "$RELEASE_TAG"` in the repository.

The workflow must exist on both the default branch and the selected tag. Only the separate manual draft job receives release write permission. It verifies the tag still points to the built commit, refuses existing drafts and releases, and compares all six file digests against their platform records. The new unpublished draft includes the four platform kits, `BloodDrop-Community-source.zip`, `install.sh` and `SHA256SUMS`. Docker and npm releases are separate.

Download the seven draft assets into a clean folder. Use `sha256sum -c SHA256SUMS` on Linux or `shasum -a 256 -c SHA256SUMS` on macOS. Check the inner manifest inside each extracted kit. Compare the source ZIP to the reviewed tag. Verify the [two-tab transfer](README.md#send-a-test-file-between-two-tabs) and test Inbox installation and updates in a disposable Linux x86-64 account. Inspect any interrupted draft manually. Publish only after review and approval. The workflow does not publish, sign, deploy a site or upload to a registry.
