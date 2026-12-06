# Spike: OpenBao-issued FDB certificates and Transit on the zone-backend path

Two questions from the SOC 2 design, where each FDB machine runs a game cluster and a customer cluster. Each
cluster trusts only its own CA. OpenBao issues short-lived client certificates, and zone-backend encrypts
customer personal data with Transit.

1. Does an FDB 8 client pick up a renewed client certificate without a restart?
2. What does Transit cost on zone-backend's request path?

Both ran on one desk (Ryzen 7 3800X, WSL2) against a throwaway `bao server -dev -dev-tls` on 127.0.0.1:8299
(in-memory storage) and a one-process TLS FDB 8.0.1 cluster on 127.0.0.1:4799.

## 1. Certificate rotation (`fdb-rotate.sh`)

- **Server:** certificate valid for 1 h, `--tls-verify-peers Check.Valid=1,I.CN=game-ca`.
- **Clients:** three long-lived `fdbcli` sessions, each reading every 5 s, each with a client certificate valid
  for 60 s from `pki-game`.
- **Renewal:** at 20 s, the certificate files of A and B are replaced (atomic rename) with 1 h certificates.
- **Forced reconnect:** at 76 s, after the first certificates expire, the server restarts, so every client must
  handshake again.

| Client | Renewed | `--knob_tls_cert_refresh_delay_seconds` | Reads (≈23) |
|---|---|---|---|
| A | yes | 5 | 22 ok, 0 errors: it reconnects with the new certificate |
| B (control) | yes | default | 14 ok, then 8 timeouts (1031) |
| C (control) | no | default | 14 ok, then 8 timeouts (1031) |

The server logged `TLSPolicyFailure Reason="preverification failed" VerifyError="certificate has expired"` for
B and C.

Findings:
- The FDB 8 client reloads its certificate in-process, but only on the `TLS_CERT_REFRESH_DELAY_SECONDS` timer.
  It does not re-read the files when it reconnects (B).
- A deployment with short-lived certificates must set this knob well below the certificate lifetime, on clients
  and servers.
- An established connection stays up after its certificate expires. Verification happens only at the
  handshake, so certificate lifetime limits new connections, not open ones.

## 2. Transit cost (`transit.py`)

One thread, one kept-alive HTTPS connection, `aes256-gcm96` key, 1000 customer rows.

| Operation | p50 | p99 | Throughput |
|---|---|---|---|
| Decrypt, one per call | 0.754 ms | 1.681 ms | 1,225 decrypts/s |
| Decrypt, batch of 100 per call | 1.448 ms | 2.935 ms | 65,756 decrypts/s |
| Envelope: local AES-GCM with a cached data key (Python) | 0.009 ms | 0.032 ms | 96,259 decrypts/s |
| Unwrap the data key (once per cache fill) | 0.764 ms | 1.544 ms | 1,241/s |

Bao refuses a batch of 800 items. It accepts 400 (`refused JSON input due to high complexity: exceeded maximum
number of strings`).

Findings:
- One call per field adds about 0.75 ms, and the call is the cost, not the cryptography.
- Batch the fields of a request into one call (≤400 items), or use envelope encryption: unwrap a data key once
  per cache fill, then decrypt locally. That is about 80× the per-field throughput even in Python.
- Caveat: Transit keeps its key in memory, so FDB-backed storage should not change these numbers, but they come
  from a dev server on localhost.

## Run

    bao server -dev -dev-tls -dev-tls-cert-dir=$PWD/tls -dev-listen-address=127.0.0.1:8299 -dev-root-token-id=spike-root &
    FDB_BIN=/path/to/fdb8/bin BAO_BIN=bao ./fdb-rotate.sh
    python3 -I transit.py   # needs python3-cryptography for the envelope row
