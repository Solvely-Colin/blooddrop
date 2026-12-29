# Contributing to BloodDrop Community

Start with [BUILD.md](BUILD.md). This repository overlays a pinned Blood checkout. Make changes here and copy the edited files into your disposable build tree. Changes made only under the ignored `blood/` directory will not be submitted.

## Report a bug or request a feature

Search this repository's Issues first. Use the bug report or feature request template for an ordinary product issue. State which build, browser and operating system you used. Give the smallest example using harmless test data. For a feature, describe what you were trying to do.

Issues are public. Never post personal data, payment details, private filenames, room codes, keys, QR images, live links, connection descriptions, full logs or screenshots containing them. Use [private reporting](SECURITY.md) for security incidents. Keep hosted billing and order requests with the seller. The upstream Blood project has a separate tracker.

The project is provided as is. Opening an issue gives others a way to reproduce or discuss the problem. It does not create a technical support agreement or guarantee a response.

## Choose the owner

| Change | Source |
| --- | --- |
| Browser UI, invitations and transfer controls | [apps/blooddrop](apps/blooddrop/) |
| Shared transfer rules and browser exports | [flow](apps/blooddrop/flow/) and [web](apps/blooddrop/web/) |
| Native Linux receiver and phone page | [inbox](apps/blooddrop/inbox/) |
| Pairing service and room transitions | [signal](apps/blooddrop-signal/) and [rooms](apps/blooddrop-signal/rooms/) |
| Transport, QR and the HTTP TLS adapter | [pkg](pkg/) |
| Changes to existing files in the pinned checkout | [patches](patches/) |

Read the pinned checkout's `AGENTS.md`, `skills/blood/SKILL.md`, `docs/style.md` and `docs/invariants.md` before changing Blood code. Keep new helpers private unless a caller outside the owner needs them. Prefer the existing parser, transport or storage owner. Keep socket and filesystem effects out of pure transfer rules.

## Verify a change

1. Add a focused regression test beside the owner. During development, run `blood test` on the affected package from the prepared Blood workspace.
2. Run the full [test and build gate](BUILD.md#verify-and-build) from a fresh base before submitting. Follow the compiler repository's additional gates for changes to its packages.
3. If you changed the browser engine, rebuild the WebAssembly and check the [bundle notes](notices/README.md). If you changed a patch, check it against a clean copy of the pinned revision. Keep generated binaries out of the source tree.
4. Test affected user flows with generated files. Compare the received bytes. Exercise rejection and cancellation as well as success. For recovery, check an interrupted transfer, a changed file and an existing destination. For Inbox pairing, test a new device, an enrolled device, a revoked label and a failed preflight.

Describe the behavior, expected result and actual result in the pull request. List the commands, operating system and browser versions you tested. Distinguish a simulator or two local tabs from a physical-device transfer. Report performance as verified payload bytes over elapsed time, along with network conditions and any retries. Run `blood profile` before proposing an optimization.

## Keep the tree shareable

Review the staged diff and file list before submitting. Exclude generated sites, binaries, private service configuration, SDKs, credentials, user files, screenshots of pairing codes and machine-specific paths. Preserve the [license](LICENSE) and [third-party notices](notices/README.md). Follow [SECURITY.md](SECURITY.md) for private reports.
