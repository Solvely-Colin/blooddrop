# webrtc.dcep

Encode and decode the OPEN and ACK messages used to establish a WebRTC
data channel in-band ([RFC 8832](https://www.rfc-editor.org/rfc/rfc8832)).
The package requires no capabilities or FFI.

```blood
let bytes = webrtc.dcep.encode(.Open(webrtc.dcep.Open {
    ordered: true,
    reliability: .Reliable,
    priority: 256,
    label: "drop",
    protocol: "blooddrop.v1",
}))?
let message = webrtc.dcep.decode(bytes.view_of())?
```

Pass a complete SCTP user message with PPID 50 to `decode`. Send DCEP
messages reliably and in order, including for unordered channels. An ACK
uses the same stream as its OPEN. The encoder emits a single byte for ACK.
The decoder also accepts the zero-padded four-byte ACK sent by Pion
datachannel v1.6.4.

The caller manages stream IDs, channel state, protocol negotiation and
stream resets on invalid messages. Validate the stream and the request
before acknowledging it. User data uses separate PPIDs. No ICE, DTLS,
SCTP transport or signaling is included.
