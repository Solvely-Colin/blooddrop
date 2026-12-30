# Source and browser dependencies

The built pages include the [BloodDrop illustrations](ARTWORK.md),
[Bricolage Grotesque](OFL-Bricolage.txt) and [Sansita Swashed](OFL-Sansita.txt).
Both font licenses are embedded in the generated pages. Keep these notices
in source and binary packages. The font data in `apps/blooddrop/type.blood`
and the illustrations in `apps/blooddrop/art.blood` are self-contained.

The project uses the [MIT license](../LICENSE). The pinned Blood distribution contributes [its own license](LICENSE), [third-party notices](Blood-THIRD-PARTY-NOTICES.md) and [Unicode license](UNICODE-LICENSE.txt). Keep those notices when redistributing copies. The upstream notices cover the complete compiler distribution. This overlay uses only part of that tree.

The browser pages are built without a CDN or runtime npm installation. The two vendored JavaScript adapters include their MIT notices. The native Linux x86-64 programs dynamically link the host's OpenSSL libraries. The packaged Linux ARM64 Inbox statically links OpenSSL 3.5, zlib and zstd; its notices ship in the kit's `inbox-licenses/` with `SOURCES.txt`. A redistribution that bundles system libraries must also carry their applicable notices. See [Linux Inbox packaging](../apps/blooddrop/inbox/packaging/README.md) and [the container recipe](https://github.com/Solvely-Colin/blooddrop/blob/main/apps/blooddrop/docker/README.md).

## Embedded WebAssembly

The [Blood browser exports](https://github.com/Solvely-Colin/blooddrop/tree/main/apps/blooddrop/web/) and [shared transfer rules](https://github.com/Solvely-Colin/blooddrop/tree/main/apps/blooddrop/flow/) build the Base64 literal in [wasm.blood](https://github.com/Solvely-Colin/blooddrop/blob/main/apps/blooddrop/wasm.blood). The reviewed module contains 103,236 bytes and has no host imports. Its SHA-256 is `23e19a816b7c394cb6734e9ad5ff3986d4e8874b5a3d06d3136dbab048f58282`.

From the output directory after [the full build](https://github.com/Solvely-Colin/blooddrop/blob/main/BUILD.md), use the complete patched workspace with LLVM's Clang and wasm-ld on PATH. Keep the native CPU override outside this subshell.

```bash
(
  set -euo pipefail
  unset BLOOD_CPU BLOOD_WASM_LD
  cd blood
  blood build blooddrop.web.init --target wasm32-unknown-unknown --cdylib -o ../flow.wasm
  sha256sum ../flow.wasm
  sed -n 's/^priv const FLOW_WASM: str = "\([^"]*\)".*/\1/p' apps/blooddrop/wasm.blood |
    base64 --decode | cmp - ../flow.wasm
)
```

The reference reproduction used Blood 0.0.25 and LLVM 23.1.7 on Windows x64 with the default CPU and linker settings. Compiler versions, target settings and workspace contents can change output. Investigate any mismatch before replacing the embedded code.

## Browser adapters

These recipes are for maintainers updating vendored source. Use a disposable directory containing the specified dependencies and esbuild 0.28.2. Retain the license block and omit the generated file's final newline when inserting its contents into the corresponding Blood raw string. The digests below include one final LF.

### Incremental SHA-256

[hash.blood](https://github.com/Solvely-Colin/blooddrop/blob/main/apps/blooddrop/hash.blood) uses [@noble/hashes 2.5.1](noble-hashes-LICENSE.txt). Save this entry as `hash.mjs`.

```js
import {sha256} from '@noble/hashes/sha2.js'
globalThis.bloodDropHash = () => sha256.create()
```

```bash
esbuild hash.mjs --bundle --format=iife --minify --target=es2020 --legal-comments=none --outfile=sha.js
sha256sum sha.js
```

Expected SHA-256 is `9fd8c53dac01e16f7c8c5bb2ea4a593eb1f19000650b60e09d18441403240a78`.

### Browser QR encoding and decoding

[qr.blood](https://github.com/Solvely-Colin/blooddrop/blob/main/apps/blooddrop/qr.blood) uses the MIT option of [qr 0.7.2](qr-LICENSE.txt). Save this entry as `qr.mjs`.

```js
import encodeQR from 'qr'
import decodeQR from 'qr/decode.js'
globalThis.dropQR = {encode: encodeQR, decode: decodeQR}
```

```bash
esbuild qr.mjs --bundle --format=iife --minify --target=es2020 --legal-comments=none --outfile=qr.js
sha256sum qr.js
```

Expected SHA-256 is `402e7faeb9f3b1fb5dbf20cc36945e6a4d6638658fdb71452177e2958ff88589`. The [terminal encoder](https://github.com/Solvely-Colin/blooddrop/tree/main/pkg/qr/) is implemented separately in Blood.
