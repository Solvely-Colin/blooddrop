# Build offline from a fresh Linux/amd64 staging directory. Copy this file
# and .dockerignore beside the release executable, its runtime, license
# notices and empty/{state,incoming} directories with mode 0700.
# docker build --network=none --pull=false -t blooddrop-inbox:local .
FROM scratch
COPY blooddrop-inbox /blooddrop-inbox
COPY runtime/ld-linux-x86-64.so.2 /lib64/ld-linux-x86-64.so.2
COPY runtime/libc.so.6 runtime/libssl.so.3 runtime/libcrypto.so.3 runtime/libz.so.1 runtime/libzstd.so.1 /lib/x86_64-linux-gnu/
COPY runtime/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
COPY notices/ /usr/share/doc/blooddrop-inbox/
COPY --chown=65532:65532 empty/ /
ENV BLOOD_INBOX_STATE=/state BLOOD_INBOX_DIR=/incoming
VOLUME ["/state", "/incoming"]
USER 65532:65532
ENTRYPOINT ["/blooddrop-inbox"]
CMD ["serve"]
