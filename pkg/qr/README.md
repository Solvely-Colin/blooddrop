# qr

Render a short printable ASCII string as a QR Code in a UTF-8 terminal.
The package uses pure Blood and requests no host capabilities. The caller
chooses where to display the result.

```blood
let symbol = qr.terminal("https://example.test/")?
std.sys.Stdio.write_out(symbol)?
```

Use a fixed-width terminal with ANSI RGB colors and Unicode half blocks.
Allow at least 50 columns and 26 lines to avoid wrapping or scrolling.
The output includes 25 newline-terminated rows, a four-module white margin
and an ANSI color reset on each row. Keep the symbol private if it contains
an invitation. It can be recovered from a log, screenshot or scrollback.

The encoder uses QR Code Model 2, version 6, byte mode, following ISO/IEC
18004. It uses medium error correction through 106 bytes and low correction
from 107 to 134 bytes. It chooses among all eight masks. Empty input, bytes
outside ASCII 32 through 126 and longer strings fail with `qr.Error`.
Encode international URL components before calling `terminal`.

The tests compare complete module grids against independent byte-mode
reference symbols and reconstruct both halves of every terminal cell.
