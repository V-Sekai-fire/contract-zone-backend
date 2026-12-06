#!/usr/bin/env bash
# Spike: does the FDB 8 client pick up a renewed client certificate without a restart?
set -u
S=$(cd "$(dirname "$0")" && pwd)
R=${FDB_BIN:?set FDB_BIN to a directory with FoundationDB 8 fdbserver and fdbcli}
BAO=${BAO_BIN:-bao}
export BAO_ADDR=https://127.0.0.1:8299 BAO_CACERT=$S/tls/vault-ca.pem BAO_TOKEN=spike-root
W=$S/fdb; rm -rf "$W"; mkdir -p "$W"/{data,log,certs}
$BAO secrets enable -path=pki-game pki > /dev/null 2>&1
$BAO secrets tune -max-lease-ttl=87600h pki-game > /dev/null
$BAO write -field=certificate pki-game/root/generate/internal common_name=game-ca ttl=8760h > "$W/certs/ca.pem"
$BAO write pki-game/roles/node allowed_domains=game.internal allow_subdomains=true server_flag=true client_flag=true max_ttl=24h > /dev/null
issue() { # name cn ttl
  local j; j=$($BAO write -format=json pki-game/issue/node common_name="$2" ttl="$3")
  echo "$j" | jq -r '.data.certificate' > "$W/certs/$1.cert.new"
  echo "$j" | jq -r '.data.private_key' > "$W/certs/$1.key.new"
  mv "$W/certs/$1.key.new" "$W/certs/$1.key"; mv "$W/certs/$1.cert.new" "$W/certs/$1.cert"
  echo "$1 notAfter $(openssl x509 -noout -enddate -in "$W/certs/$1.cert" | cut -d= -f2)"
}
issue server server.game.internal 1h
for c in a b c; do issue $c client-$c.game.internal 60s; done
echo "spike:spike@127.0.0.1:4799:tls" > "$W/fdb.cluster"
VERIFY="Check.Valid=1,I.CN=game-ca"
start_server() {
  setsid $R/fdbserver -p 127.0.0.1:4799:tls -C "$W/fdb.cluster" -d "$W/data" -L "$W/log" \
    --tls-certificate-file "$W/certs/server.cert" --tls-key-file "$W/certs/server.key" --tls-ca-file "$W/certs/ca.pem" \
    --tls-verify-peers "$VERIFY" > "$W/server.out" 2>&1 &
  echo $! > "$W/server.pid"
}
start_server; sleep 3
cli_once() { $R/fdbcli -C "$W/fdb.cluster" --tls-certificate-file "$W/certs/server.cert" --tls-key-file "$W/certs/server.key" --tls-ca-file "$W/certs/ca.pem" --tls-verify-peers "$VERIFY" "$@"; }
cli_once --exec 'configure new single memory' --timeout 20 2>&1 | tail -1
sleep 3
cli_once --exec 'writemode on; set spike ok' --timeout 20 2>&1 | tail -1
# Three long-lived clients reading commands from files, one get every 5 s.
for c in a b c; do
  knob=""; [ $c = a ] && knob="--knob_tls_cert_refresh_delay_seconds=5"
  : > "$W/$c.cmd"
  (setsid bash -c "tail -f '$W/$c.cmd' | $R/fdbcli -C '$W/fdb.cluster' --tls-certificate-file '$W/certs/$c.cert' --tls-key-file '$W/certs/$c.key' --tls-ca-file '$W/certs/ca.pem' --tls-verify-peers '$VERIFY' $knob" > "$W/$c.out" 2>&1 &)
done
t0=$(date +%s)
tick() { for c in a b c; do echo "option on TIMEOUT 4000"$'\n'"get spike" >> "$W/$c.cmd"; done; }
for i in $(seq 1 4); do tick; sleep 5; done                  # t≈0-20: all valid
issue a client-a.game.internal 1h; issue b client-b.game.internal 1h   # renew A and B; C left to expire
while [ $(( $(date +%s) - t0 )) -lt 75 ]; do tick; sleep 5; done        # first certs expire at ~60 s
echo "restart server at t=$(( $(date +%s) - t0 ))s (every client must handshake again)"
kill "$(cat "$W/server.pid")"; sleep 2; start_server
for i in $(seq 1 8); do echo "t=$(( $(date +%s) - t0 ))s" >> "$W/marks"; for c in a b c; do echo "--- t=$(( $(date +%s) - t0 ))" >> "$W/$c.out"; done; tick; sleep 5; done
for c in a b c; do
  after=$(sed -n '/restart/,$p' "$W/$c.out" 2>/dev/null)
  echo "== client $c: last 6 results"
  grep -E "is \`ok'|ERROR|timed out|Timeout|1031|error" "$W/$c.out" | tail -6
done
grep -h -o -E 'Type="TLSCertificateRefresh[A-Za-z]*"|Type="TLS[A-Za-z]*Error[A-Za-z]*"|Type="TLSPolicyFailure"|Type="PeerCertificateVerif[a-zA-Z]*"' "$W"/log/*.xml 2>/dev/null | sort | uniq -c
pkill -f "[t]ail -f $W/" ; kill "$(cat "$W/server.pid")" 2>/dev/null; pkill -f "[f]db.cluster --tls" ; true
