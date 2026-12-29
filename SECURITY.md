# Security policy

BloodDrop Community is experimental. Blood is pre-alpha. The native transport and its dependencies still need specialist review. Evaluate with generated files and a dedicated, unprivileged account.

## Report a concern privately

For an incident involving a self-hosted installation, contact its operator privately. For a code issue, use **Security → Report a vulnerability** in this repository when available. If that option is missing, ask the maintainer privately for a reporting channel before sharing any details. Keep sensitive reports out of public issues, discussions and pull requests.

Include the affected version, operating system, browser, expected behavior, observed impact and minimal steps using generated test data. Describe the connection as loopback, LAN, routed private network or internet. Remove device keys, QR images, signing material, access tokens, full invitation links, addresses, network descriptions, logs, filenames and user files.

## Protect an installation

- Serve generated pages on a dedicated, trusted HTTPS origin. A person who controls the page can change the JavaScript and read data available to that page.
- Access-control the pairing service. Origin validation is separate from user authentication. Keep request bodies and pairing codes out of logs.
- Confirm all eight digits between browser peers. Treat a first-use Inbox QR as permission to enroll and write files.
- Keep the receiver's private key directory separate from incoming files. Apply a storage quota and restrict write access. A verified digest confirms the transferred bytes. It does not establish that a file is safe to open.
- If a device is lost, stop active transfers and revoke the label on the receiving machine. If an invitation is exposed, stop the pairing session and check the enrolled devices before trying again.
- Rebuild with supported, patched OpenSSL and system CA packages. The native TLS and DTLS adapters run with the receiver's process privileges. Keep compiler, SDK and credential directories out of distributed archives.
