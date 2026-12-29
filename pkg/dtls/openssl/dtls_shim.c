/* DTLS 1.2 over OpenSSL datagram memory BIOs. One owner per session.
 * The only trust anchor is the exact SHA-256 leaf pin from authenticated signaling.
 * Borrowed Blood buffers never escape a call. No file, socket or logging callbacks. */
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <winsock2.h>
#else
#include <sys/time.h>
#endif
#include <stdint.h>
#include <string.h>
#include <openssl/ssl.h>
#include <openssl/err.h>
#include <openssl/ec.h>
#include <openssl/x509v3.h>

#if OPENSSL_VERSION_NUMBER < 0x30500000L
#error "dtls.openssl requires OpenSSL 3.5 or newer"
#endif

typedef struct {
    SSL *ssl;
    unsigned char pin[32];
    uint32_t mtu;
    int pinned, verified, ready, failed;
} session;

static int digest(X509 *leaf, unsigned char *out) {
    unsigned int len = 0;
    return leaf && X509_digest(leaf, EVP_sha256(), out, &len) == 1 && len == 32;
}

/* A narrowly scoped override for a pinned, self-signed, unexpired WebRTC peer.
 * Preserve OpenSSL failures for all other chain and purpose errors. */
static int verify_leaf(int ok, X509_STORE_CTX *store) {
    SSL *ssl = X509_STORE_CTX_get_ex_data(store, SSL_get_ex_data_X509_STORE_CTX_idx());
    session *s = ssl ? SSL_get_app_data(ssl) : NULL;
    X509 *leaf = X509_STORE_CTX_get_current_cert(store);
    unsigned char actual[32];
    if (!s || !s->pinned || X509_STORE_CTX_get_error_depth(store) != 0 ||
        (!ok && X509_STORE_CTX_get_error(store) != X509_V_ERR_DEPTH_ZERO_SELF_SIGNED_CERT) ||
        !digest(leaf, actual) || CRYPTO_memcmp(actual, s->pin, 32) != 0 ||
        X509_cmp_current_time(X509_get0_notBefore(leaf)) >= 0 ||
        X509_cmp_current_time(X509_get0_notAfter(leaf)) <= 0) {
        X509_STORE_CTX_set_error(store, X509_V_ERR_CERT_REJECTED);
        return 0;
    }
    X509_STORE_CTX_set_error(store, X509_V_OK);
    s->verified = 1;
    return 1;
}

static int identity(SSL_CTX *ctx, unsigned char *out) {
    EVP_PKEY *key = EVP_EC_gen("prime256v1");
    X509 *cert = X509_new();
    BIGNUM *serial = BN_new();
    X509_NAME *name = cert ? X509_get_subject_name(cert) : NULL;
    int ok = key && name && serial && X509_set_version(cert, 2) &&
        BN_rand(serial, 128, BN_RAND_TOP_ONE, BN_RAND_BOTTOM_ANY) &&
        BN_to_ASN1_INTEGER(serial, X509_get_serialNumber(cert)) &&
        X509_gmtime_adj(X509_getm_notBefore(cert), -300) &&
        X509_gmtime_adj(X509_getm_notAfter(cert), 86400) &&
        X509_NAME_add_entry_by_txt(name, "CN", MBSTRING_ASC,
            (const unsigned char *)"WebRTC", -1, -1, 0) &&
        X509_set_issuer_name(cert, name) && X509_set_pubkey(cert, key) &&
        X509_sign(cert, key, EVP_sha256()) > 0 && digest(cert, out) &&
        SSL_CTX_use_certificate(ctx, cert) == 1 && SSL_CTX_use_PrivateKey(ctx, key) == 1 &&
        SSL_CTX_check_private_key(ctx) == 1;
    BN_free(serial);
    X509_free(cert);
    EVP_PKEY_free(key);
    return ok;
}

void blood_dtls_free(session *s) {
    if (s) {
        SSL_free(s->ssl);
        OPENSSL_clear_free(s, sizeof(*s));
    }
    ERR_clear_error();
}

session *blood_dtls_new(uint32_t mtu, unsigned char *out, size_t len) {
    if (!out || len != 32 || mtu < 1200 || mtu > 16384 ||
        OPENSSL_init_crypto(OPENSSL_INIT_NO_LOAD_CONFIG, NULL) != 1) return NULL;
    ERR_clear_error();
    session *s = OPENSSL_zalloc(sizeof(*s));
    SSL_CTX *ctx = SSL_CTX_new(DTLS_method());
    BIO *in = BIO_new(BIO_s_dgram_mem()), *tx = BIO_new(BIO_s_dgram_mem());
    if (!s || !ctx || !in || !tx ||
        !SSL_CTX_set_min_proto_version(ctx, DTLS1_2_VERSION) ||
        !SSL_CTX_set_max_proto_version(ctx, DTLS1_2_VERSION) ||
        !SSL_CTX_set_cipher_list(ctx, "ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-ECDSA-CHACHA20-POLY1305:ECDHE-ECDSA-AES256-GCM-SHA384") ||
        !SSL_CTX_set1_groups_list(ctx, "X25519:P-256") || !identity(ctx, out)) goto fail;
    SSL_CTX_set_session_cache_mode(ctx, SSL_SESS_CACHE_OFF);
    SSL_CTX_set_options(ctx, SSL_OP_NO_QUERY_MTU | SSL_OP_NO_RENEGOTIATION |
        SSL_OP_NO_TICKET | SSL_OP_NO_COMPRESSION);
    SSL_CTX_set_verify(ctx, SSL_VERIFY_PEER | SSL_VERIFY_FAIL_IF_NO_PEER_CERT, verify_leaf);
    SSL_CTX_set_verify_depth(ctx, 0);
    SSL_CTX_set_max_cert_list(ctx, 16384);
    SSL_CTX_set_read_ahead(ctx, 1);
    s->ssl = SSL_new(ctx);
    if (!s->ssl || !SSL_set_app_data(s->ssl, s) || SSL_set_mtu(s->ssl, mtu) <= 0) goto fail;
    s->mtu = mtu;
    SSL_set_bio(s->ssl, in, tx);
    SSL_CTX_free(ctx);
    return s;
fail:
    BIO_free(in);
    BIO_free(tx);
    SSL_CTX_free(ctx);
    blood_dtls_free(s);
    return NULL;
}

static int failed(session *s) {
    s->failed = 1;
    ERR_clear_error();
    return -1;
}

static int progress(session *s, int result) {
    int err = SSL_get_error(s->ssl, result);
    if (err == SSL_ERROR_WANT_READ || err == SSL_ERROR_WANT_WRITE) return 0;
    if (err == SSL_ERROR_ZERO_RETURN) return -2;
    return failed(s);
}

static int handshake(session *s) {
    ERR_clear_error();
    int rc = SSL_do_handshake(s->ssl);
    if (rc != 1) return progress(s, rc);
    if (!s->verified || SSL_get_verify_result(s->ssl) != X509_V_OK ||
        !SSL_get0_peer_certificate(s->ssl) || SSL_get_extms_support(s->ssl) != 1 ||
        SSL_version(s->ssl) != DTLS1_2_VERSION) return failed(s);
    s->ready = 1;
    return 1;
}

int32_t blood_dtls_start(session *s, uint32_t client, const unsigned char *pin, size_t len) {
    if (!s || s->pinned || !pin || len != 32) return -1;
    memcpy(s->pin, pin, 32);
    s->pinned = 1;
    if (client) {
        SSL_set_connect_state(s->ssl);
    } else {
#ifndef OPENSSL_NO_SRTP
        /* Some WebRTC peers require a use_srtp reply even on data-only
         * connections. Respond only to offers. No media keys are exported. */
        if (SSL_set_tlsext_use_srtp(s->ssl,
                "SRTP_AEAD_AES_128_GCM:SRTP_AEAD_AES_256_GCM") != 0) return failed(s);
#endif
        SSL_set_accept_state(s->ssl);
    }
    return handshake(s);
}

int32_t blood_dtls_feed(session *s, const unsigned char *data, size_t len) {
    if (!s || !s->pinned || s->failed || !data || len == 0 || len > 18432) return -1;
    BIO *in = SSL_get_rbio(s->ssl);
    if (BIO_ctrl_pending(in) || BIO_ctrl_pending(SSL_get_wbio(s->ssl))) return -3;
    if (BIO_write(in, data, (int)len) != (int)len) return failed(s);
    return s->ready ? 1 : handshake(s);
}

int32_t blood_dtls_take(session *s, unsigned char *out, size_t cap) {
    if (!s || !out || cap < s->mtu || s->failed) return -1;
    BIO *tx = SSL_get_wbio(s->ssl);
    if (!BIO_ctrl_pending(tx)) return 0;
    int n = BIO_read(tx, out, (int)cap);
    if (n <= 0 || (uint32_t)n > s->mtu) return failed(s);
    return n;
}

uint32_t blood_dtls_limit(session *s) {
    if (!s || !s->ready || s->failed) return 0;
    size_t n = DTLS_get_data_mtu(s->ssl);
    return n && n < s->mtu ? (uint32_t)n : 0;
}

int32_t blood_dtls_write(session *s, const unsigned char *data, size_t len) {
    if (!s || !s->ready || !data || !len || len > blood_dtls_limit(s)) return -1;
    if (BIO_ctrl_pending(SSL_get_wbio(s->ssl))) return -3;
    ERR_clear_error();
    size_t sent = 0;
    if (SSL_write_ex(s->ssl, data, len, &sent) != 1 || sent != len) return failed(s);
    return 1;
}

int32_t blood_dtls_read(session *s, unsigned char *out, size_t cap) {
    if (!s || !s->ready || s->failed || !out || cap < 16384) return -1;
    ERR_clear_error();
    size_t n = 0;
    int rc = SSL_read_ex(s->ssl, out, cap, &n);
    return rc == 1 ? (int)n : progress(s, rc);
}

int64_t blood_dtls_timeout(session *s) {
    struct timeval tv;
    if (!s || s->failed || DTLSv1_get_timeout(s->ssl, &tv) != 1) return -1;
    return (int64_t)tv.tv_sec * 1000 + (tv.tv_usec + 999) / 1000;
}

int32_t blood_dtls_tick(session *s) {
    if (!s || s->failed || !s->pinned) return -1;
    if (BIO_ctrl_pending(SSL_get_wbio(s->ssl))) return -3;
    ERR_clear_error();
    if (DTLSv1_handle_timeout(s->ssl) < 0) return failed(s);
    return 0;
}

int32_t blood_dtls_shutdown(session *s) {
    if (!s || !s->ready || s->failed) return -1;
    if (BIO_ctrl_pending(SSL_get_wbio(s->ssl))) return -3;
    ERR_clear_error();
    int rc = SSL_shutdown(s->ssl);
    return rc >= 0 ? rc : progress(s, rc);
}
