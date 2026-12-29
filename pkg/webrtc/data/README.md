# webrtc.data

One in-band WebRTC data channel per bidirectional SCTP stream. This package
has no capabilities, background tasks, clocks, native dependencies or sockets.
It consumes **complete** messages. The transport owns reassembly, congestion
control, retransmission, and stream resets.

## Connecting

1. Reserve an unused stream in both directions within the negotiated stream
   count. Bind one `Channel.new(role, stream, limits)` to it. Use the local
   DTLS role. Clients initiate on even IDs and servers on odd IDs.
2. The initiator calls `open` and submits its bytes on that stream with PPID
   50, ordered and reliable. The peer calls `receive`. For `.Accepted(ack)`,
   submit the reply on the same stream with those same settings before sending
   user data. Read `options()` for label, protocol, priority and policy.
3. `.Acknowledged` reports DCEP acknowledgment. A channel can also become
   open when the first user message overtakes the ACK. Before either arrives,
   `reserve` forces ordered delivery even for an unordered channel.

Keep application consent separate. Opening a channel never authorizes a
file write. For control messages allow up to 131082 bytes (12-byte OPEN
header plus two 65535-byte fields). Apply the application receive limit
to user messages before allocating reassembly storage. Bound aggregate
memory, channel count, and outstanding message count at the association.

## Sending and receiving

```blood
let delivery = channel.reserve(.Binary, chunk)?
```

The delivery borrows the caller's chunk. Submit its payload with the returned
PPID, order and reliability. Keep storage alive through submission. If the
transport retains bytes asynchronously, transfer ownership of the backing
buffer separately. Empty messages borrow a one-byte zero placeholder.

* Charge exactly `delivery.payload.len()` until drained from the local queue
  or rejected by the transport. Call `release` exactly once for those bytes.
  A drain is **not** confirmation that the remote application saved the file.
* `WouldBlock` leaves the caller's bytes and the channel unchanged. Pause
  reads. A true result from `release` or `set_window` signals room for one
  full chunk. Use `available()` for smaller sends.
* For `.Text` and `.Binary`, consume the original receive buffer. For
  `.EmptyText` and `.EmptyBinary`, ignore all filler bytes.
* A receive error that transitions to `.Closing` requires an outgoing reset.
  On local close or incoming reset, request that reset if `close()` returns
  true. After both resets complete call `finish_reset()`. Discard the old
  channel before reusing its stream ID.

## Tuning a file sender

Set `Limits.send` to the smaller of the peer's effective maximum and the
application chunk limit. A useful starting cap without SCTP interleaving
is 16 KiB including application framing ([RFC 8831 §6.6](https://www.rfc-editor.org/rfc/rfc8831#section-6.6)).
Use a reliable ordered channel. Keep a separate hard memory ceiling in
`capacity`. The initial local window equals that ceiling. Call `set_window`
before the first send to start smaller.

Choose a queue target from observed delivery rate and refill delay. For
example, a 5 ms producer stall at 100 Mbit/s consumes about 62500 bytes,
or four 16 KiB chunks. At 5 Mbit/s it consumes about 3125 bytes. These are
illustrative calculations, not measured rates. The local queue covers
producer stalls. SCTP manages bytes in flight on the network. Shrinking the
window never discards queued data. Stop feeding it until capacity returns.
On a path change, remeasure with a small window and respect transport
backpressure. Keep file chunks on demand instead of loading the entire file.

## Verification

Run from the Blood checkout.

```sh
blood test pkg/webrtc/
blood test pkg/webrtc/data -k bursts --seeds 0:1000
blood test pkg/webrtc/data -k "binary path" --engine native
blood check pkg/webrtc/
blood lint pkg/webrtc/
```

The allocation and buffer-copy budgets cover reservation, classification
and release. They exclude setup, file I/O, SCTP, DTLS and network traffic.
See [RFC 8832 §6](https://www.rfc-editor.org/rfc/rfc8832#section-6) for
the opening handshake and [RFC 8831 §6.7](https://www.rfc-editor.org/rfc/rfc8831#section-6.7)
for reset handling.
