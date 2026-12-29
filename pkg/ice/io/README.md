# ice.io

Optional host operations for [ice](../README.md). `hosts` needs
`std.sys.Net` and gathers IPv4 endpoints on a wildcard-bound UDP socket.
`credentials`, `tie_breaker` and `transaction_id` use `std.sys.Random`.
`send_direct` borrows the caller's buffer and selected socket, checks
consent and rejects relayed routes. The caller retains socket ownership.
