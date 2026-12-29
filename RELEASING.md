# BloodDrop Community releases

The [Community workflow](.github/workflows/community.yml) checks pull requests, pushes to main and version tags. They can build and test the code but cannot create or edit a release. Only a manual run against an existing version tag can create an unpublished draft.

## Before tagging

1. Review the tracked Community source. Keep private operations, hosted assets, test records, keys and binaries out of Git. Confirm the MIT license, dependency notices and private security channel.
2. Follow [BUILD.md](BUILD.md). The workflow uses Ubuntu 26.04 x86-64, Clang 21, OpenSSL 3.5 and the pinned Blood 0.0.25 compiler. The compiler requires x86-64-v3. The programs are built with `BLOOD_CPU=generic`.
3. Make sure the version reported by `./blooddrop-inbox --version` matches the intended tag without its leading `v`. Keep the numbered build instructions in sync. Require passing checks and review before tagging the intended commit on main.

## Prepare a draft

For an approved, existing tag, run the following from the repository, replacing the example with that tag.

```bash
gh workflow run community.yml --ref v0.28.0
```

The workflow must already exist on the default branch and on the selected tag. It checks the tag format, ancestry and version. Only the separate draft job receives release write permission. It checks the tag still points to the built commit, rejects an existing draft or published release, verifies checksums and uploads four files into a new draft. It never publishes. If a release is already being prepared by hand, continue that process instead of dispatching this workflow.

| File | What to check |
| --- | --- |
| `BloodDrop-Community-source.zip` | Complete tracked source overlay and patches, without the upstream checkout or Git history |
| `BloodDrop-Linux-x86_64.tar.gz` | Same source and notices, matching desktop and Inbox executables, pages, installer and inner checksums |
| `install.sh` | Self-contained Linux Inbox installer with project and hash adapter notices |
| `SHA256SUMS` | SHA-256 values for the other three assets |

## Review before publication

Download the four draft assets into a clean directory. Run `sha256sum -c SHA256SUMS`, extract the Linux archive and repeat the check inside its folder. Verify the source ZIP against the exact tag. Run the [two-tab transfer](README.md#send-a-test-file-between-two-tabs), then test [Inbox installation and upgrades](INBOX.md#install-and-upgrade) in an isolated account. Review filenames, notices, digests and release notes. Checksums alone do not authenticate a download.

Keep Windows, Docker and npm packaging under separate review. The workflow has no registry or website deployment step. If a build or upload fails, inspect any partial draft before proceeding. Never replace a published tag or its files. Publish only after explicit approval.
