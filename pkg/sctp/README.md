# sctp

An early pure Blood SCTP implementation with negotiated streams.
No sockets, system clock, native libraries or WebRTC dependency. The
application supplies authenticated SCTP packets, negotiated limits and a
monotonic millisecond clock. The intended WebRTC transport is SCTP inside
DTLS. CRC32C detects corruption and does not authenticate a peer.

## Drive the association

1. Supply a fresh random nonzero local verification tag and random initial
   TSN from the host. Start `Connect.new(local, peer_port, mtu, slots, ipv6)`
   for an active open on stream 0. Poll immediately, then after input and at
   the next deadline. Send each packet as a separate datagram. Feed INIT ACK
   and COOKIE ACK to `Connect.receive` until it returns the association.
   `Association.established` also accepts externally negotiated parameters
   for a fresh association with sequence numbers starting at zero.
2. Call `send(ppid, bytes)` once per nonempty user message. The sender
   retains encoded DATA in a bounded ring until cumulatively acknowledged.
   On `WouldBlock`, keep the original message and retry after progress.
   `available()` is **local** queue space. It is not bandwidth or peer credit.
3. Pass complete packets to `receive`. Drain `read(mut out)` until it
   returns `.None`. Each success replaces the caller's output buffer with
   one ordered message and returns its PPID. Reuse the output buffer.
4. Call `poll(now)` after queuing, receiving, reading, shutdown and at each
   `deadline()`. Hand off the borrowed packet before touching the association
   again. Poll only when the transport is ready to send. Polling records a
   transmission. Pace bursts in the host loop and yield to incoming traffic.
   Service pending SACKs promptly, including after a receive-window update.
5. `shutdown()` blocks new sends and drains outstanding DATA. Continue to
   service both directions until `.Closed`, `.Aborted` or a timeout. Discard
   packets with bad checksum or association ID. Treat unsupported peer
   features, invalid protocol state and retry exhaustion as session errors.

## Open and negotiate

One reliable stream is the default. Before polling an active open, call
`with_features(Features { streams: 4, partial: true, interleaving: true, reset: true })`.
Use `features()` on the established association to see what both peers support.
The negotiated symmetric stream count is the smaller of the local offer
and both peer counts. Allocate stream IDs within that range.

For a passive open, create a `Listener` for **one authenticated peer**
with its own unpredictable 32-byte challenge. Use a fresh challenge per
open. Send the reply from `init`, then call `accept` with COOKIE ECHO and
poll the resulting association for COOKIE ACK. Keep duplicate INITs on
the same listener. Pending state expires after 60 seconds. This stateful
challenge is scoped to the authenticated lower-layer connection. Do not
expose it as a stateless public UDP listener or reuse challenges.
For crossed INITs call `Connect.reply_to_init` with the same fresh challenge
on retries and give subsequent replies to `Connect.receive`.

## Messages and resets

Use `send_message(message, bytes, now)` and `read_message(mut out)` when
stream identity and order matter. The short `read` form discards metadata.
The send policy stays local. Ordered messages default to reliable delivery.

```blood
let message = sctp.Message {
    stream: 1, ppid: 53, ordered: false,
    reliability: .LifetimeMillis(250),
}
association.send_message(message, bytes, now)?
```

* Each stream has independent sequence numbers. Unordered messages can
  pass missing ordered messages. With I-DATA, the scheduler can switch
  reliable streams between fragments. Partial messages keep consecutive
  TSNs so a skip never covers another stream's reliable data.
* `.MaxRetransmits(n)` and `.LifetimeMillis(ms)` require negotiated partial
  reliability. Timed expiry starts at enqueue. Skip signaling waits for
  earlier reliable data to clear. `abandoned()` counts messages. Use
  reliable delivery for file bytes.
* `reset_stream(id)` starts one outgoing stream reset after the send queue
  drains. Retry on `WouldBlock`. Drain reads and consume
  `take_incoming_reset()` and `take_outgoing_reset()` events promptly.
  A WebRTC close resets both directions before reusing the stream.
  This implementation supports individual outgoing SSN resets and their
  responses, not all RE-CONFIG parameter combinations.

## Memory and path changes

The MTU is the SCTP packet budget after transport overhead. Choose a
multiple of four in 256..65532. Each DATA fragment carries at most
`path_mtu() - 28` bytes for DATA and `path_mtu() - 32` for I-DATA. The implementation preallocates two rings with `slots`
entries each. Each ring is capped at 32 MiB of packet storage, plus
metadata. Budget for both rings, control buffers and caller-owned I/O.
An active open needs at least 1500 bytes of advertised receive space.

For example, with a 1200-byte SCTP packet budget and 128 slots, each
direction holds 150016 payload bytes in full fragments. A 16 KiB message
takes 14 slots. Size the ring for the bandwidth-delay product, constrained
by available memory. Agree a message limit that fits the receive ring at
the peer's fragment size. A message occupying the entire receive ring
without its final fragment fails with `TooLarge`.

The sender tracks receiver credit, congestion, RTT variation and timeout.
Slow start credits at most two full chunks per SACK and never more than
newly acknowledged bytes. Three fresh gap reports can trigger fast retry.

Use `discover_mtu(base, nonce, now)` with an empty send queue, a known
working aligned base and a fresh nonzero nonce. The transport must disable
IP fragmentation. The search uses padded HEARTBEATs and matching ACKs,
tries each candidate up to three times and increases the send size
automatically. Check `path_mtu()` for the current usable SCTP budget and
`is_probing()` for completion. The configured MTU is the ceiling.
On migration, revalidate the current budget, then call `reset_path`.
It preserves queued data, cancels outstanding probes and resets timing.
Restart discovery when drained. If the path cannot carry an already
assigned fragment, reconnect with a smaller ceiling and resume at an
application-confirmed offset. Continuous black-hole detection is outside
this bounded search.

## Scope

The package implements a subset of [SCTP](https://www.rfc-editor.org/rfc/rfc9260)
for an authenticated transport. It includes [partial reliability](https://www.rfc-editor.org/rfc/rfc3758),
[interleaving](https://www.rfc-editor.org/rfc/rfc8260),
[stream resets](https://www.rfc-editor.org/rfc/rfc6525) and
[packet size probes](https://www.rfc-editor.org/rfc/rfc8899#section-6.2.1.2).
It does not implement multihoming, DTLS, ICE or browser signaling.
WebRTC PPIDs, labels and channel establishment belong in the WebRTC packages.

## Verification

```sh
blood test --engine native pkg/sctp/
blood check pkg/sctp/
blood lint pkg/sctp/
```

The package tests use in-memory associations. Measure end-to-end file
delivery separately to include WebRTC negotiation, DTLS, storage and
physical network conditions.
