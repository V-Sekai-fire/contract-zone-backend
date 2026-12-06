# Spike: cost of OpenBao Transit on zone-backend's request path. Single decrypt, batch decrypt, and envelope
# encryption with a cached data key (one Bao call, then local AES-GCM).
import base64, http.client, json, os, ssl, statistics, sys, time
S = os.path.dirname(os.path.abspath(__file__))
ctx = ssl.create_default_context(cafile=f"{S}/tls/vault-ca.pem")
conn = http.client.HTTPSConnection("127.0.0.1", 8299, context=ctx)  # one kept-alive connection
H = {"X-Vault-Token": "spike-root", "Content-Type": "application/json"}
def call(method, path, body=None):
    conn.request(method, "/v1/" + path, json.dumps(body) if body is not None else None, H)
    r = conn.getresponse(); data = r.read()
    if r.status >= 300: raise SystemExit(f"{path}: {r.status} {data[:200]}")
    return json.loads(data) if data else {}
try: call("POST", "sys/mounts/transit", {"type": "transit"})
except SystemExit: pass
call("POST", "transit/keys/customer", {"type": "aes256-gcm96"})
pii = [base64.b64encode(f"player{i}@example.org|Name {i}|+81-90-0000-{i:04d}".encode()).decode() for i in range(1000)]
cts = []
for k in range(0, 1000, 100):  # Bao refuses a 1000-item batch ("exceeded maximum number of strings")
    cts += [c["ciphertext"] for c in call("POST", "transit/encrypt/customer", {"batch_input": [{"plaintext": p} for p in pii[k:k+100]]})["data"]["batch_results"]]
def bench(name, fn, n, per):
    t = []
    for i in range(n):
        a = time.perf_counter(); fn(i); t.append(time.perf_counter() - a)
    t.sort(); total = sum(t)
    print(f"{name:34s} p50 {t[len(t)//2]*1e3:7.3f} ms  p99 {t[int(len(t)*0.99)]*1e3:7.3f} ms  {n*per/total:10.0f} decrypts/s")
bench("single decrypt per call", lambda i: call("POST", "transit/decrypt/customer", {"ciphertext": cts[i % 1000]}), 2000, 1)
bench("batch decrypt, 100 per call", lambda i: call("POST", "transit/decrypt/customer", {"batch_input": [{"ciphertext": c} for c in cts[(i%10)*100:(i%10)*100+100]]}), 200, 100)
# Envelope: Bao returns a data key once (wrapped copy goes into FDB next to the rows); rows are sealed locally.
dk = call("POST", "transit/datakey/plaintext/customer", {})["data"]
try:
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM
    g = AESGCM(base64.b64decode(dk["plaintext"])); rows = [(os.urandom(12), None) for _ in range(1000)]
    rows = [(n, g.encrypt(n, base64.b64decode(p), None)) for (n, _), p in zip(rows, pii)]
    bench("envelope: local AES-GCM decrypt", lambda i: g.decrypt(rows[i % 1000][0], rows[i % 1000][1], None), 100000, 1)
except ImportError:
    print("envelope: python cryptography not installed; local AES-GCM not measured")
bench("unwrap data key (once per cache fill)", lambda i: call("POST", "transit/decrypt/customer", {"ciphertext": dk["ciphertext"]}), 500, 1)
