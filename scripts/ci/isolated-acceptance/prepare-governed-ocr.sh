#!/usr/bin/env bash
# Isolated GitHub Actions-only OCR/TLS infrastructure. No product configuration edits persist.
set -euo pipefail
set +x
umask 077
[[ "${GITHUB_ACTIONS:-}" == true && "${GITHUB_REF:-}" == refs/heads/remediation/mizan-integrity ]]
root="$RUNNER_TEMP/mizan-governed-ocr"
mkdir -m 700 "$root"
# Docker requires an explicit user-configured subnet for static private IPs.
subnet="$(python3 - <<'NET'
import ipaddress, json, subprocess
routes=json.loads(subprocess.check_output(['ip','-j','-4','route','show']))
used=[ipaddress.ip_network(r['dst'], strict=False) for r in routes if r.get('dst') and r['dst']!='default']
ids=subprocess.check_output(['docker','network','ls','-q'],text=True).split()
for n in json.loads(subprocess.check_output(['docker','network','inspect',*ids])) if ids else []:
    for c in n.get('IPAM',{}).get('Config',[]) or []:
        if c.get('Subnet') and ':' not in c['Subnet']: used.append(ipaddress.ip_network(c['Subnet']))
for raw in ('10.253.240.0/28','172.30.240.0/28','192.168.253.240/28'):
    net=ipaddress.ip_network(raw)
    if not any(net.overlaps(u) for u in used): print(net); break
else: raise SystemExit('No non-overlapping isolated CI subnet available')
NET
)"
docker network create --internal --subnet "$subnet" "mizan-ocr-$GITHUB_RUN_ID" >/dev/null
read -r worker_ip wrong_ip < <(python3 - "$subnet" <<'IP'
import ipaddress, sys
net=ipaddress.ip_network(sys.argv[1]); assert net.version==4 and net.is_private and net.num_addresses>=16
print(net[-2],net[-3])
IP
)

test ! -e supabase/functions/.env
test ! -e supabase/functions/mizan-ocr-transport-probe
/usr/bin/python3 scripts/ci/isolated-acceptance/generate-governed-fixtures.py tests/fixtures
openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 1 -subj '/CN=Mizan disposable OCR CA' -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout "$root/ca.key" -out "$root/ca.pem" >/dev/null 2>&1
openssl req -new -newkey rsa:2048 -nodes -sha256 -subj '/CN=mizan-ocr' -keyout "$root/tls.key" -out "$root/tls.csr" >/dev/null 2>&1
printf 'subjectAltName=IP:%s\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\n' "$worker_ip" > "$root/extensions"
openssl x509 -req -in "$root/tls.csr" -CA "$root/ca.pem" -CAkey "$root/ca.key" -CAcreateserial -days 1 -sha256 -extfile "$root/extensions" -out "$root/tls.pem" >/dev/null 2>&1
for name in worker-token attestation-key receipt-key; do
  openssl rand -hex 32 > "$root/$name"
  printf '::add-mask::%s\n' "$(cat "$root/$name")"
done
{
  printf 'MIZAN_METER_IDENTITY_KEY_ID=ci_ephemeral\n'
  printf 'MIZAN_METER_IDENTITY_HMAC=%s\n' "$(cat "$root/attestation-key")"
  printf 'MIZAN_IDENTITY_WORKER_TOKEN=%s\n' "$(cat "$root/worker-token")"
  printf 'MIZAN_IDENTITY_WORKER_URL=https://%s:57892/v1/meter-serial\n' "$worker_ip"
  printf 'MIZAN_TEST_OCR_WRONG_URL=https://%s:57892/v1/meter-serial\n' "$wrong_ip"
  printf 'MIZAN_TEST_OCR_CA_B64=%s\n' "$(base64 -w0 "$root/ca.pem")"
} > supabase/functions/.env
# A CI-only entry point uses the existing handler and a CA only for the exact
# isolated worker URL. All other calls retain normal trust. Never deploy it.
cp supabase/functions/mizan-subscriber-capture/index.ts "$root/original-index.ts"
cp scripts/ci/isolated-acceptance/governed-ocr-edge-entry.ts supabase/functions/mizan-subscriber-capture/index.ts
mkdir supabase/functions/mizan-ocr-transport-probe
cp scripts/ci/isolated-acceptance/edge-ca-probe.ts supabase/functions/mizan-ocr-transport-probe/index.ts
cp supabase/config.toml "$root/original-config.toml"
printf '\n[functions.mizan-ocr-transport-probe]\nverify_jwt = true\nentrypoint = "./functions/mizan-ocr-transport-probe/index.ts"\n' >> supabase/config.toml
# Only source files enter Docker build context, never ephemeral keys.
mkdir "$root/build"
cp supabase/scripts/meter-identity-worker/worker.py "$root/build/"
cp scripts/ci/isolated-acceptance/isolated-ocr-server.py "$root/build/"
cat > "$root/build/Dockerfile" <<'EOF'
FROM ubuntu:24.04
RUN apt-get update -qq && apt-get install -y --no-install-recommends python3 python3-pil tesseract-ocr tesseract-ocr-eng && rm -rf /var/lib/apt/lists/*
WORKDIR /opt/mizan-worker
COPY worker.py isolated-ocr-server.py ./
CMD ["python3","isolated-ocr-server.py"]
EOF
docker build -t mizan-ci-ocr:"$GITHUB_RUN_ID" "$root/build" > "$RUNNER_TEMP/mizan-ocr-build.log" 2>&1
mkdir -m 700 "$root/worker"
cp "$root"/{tls.pem,tls.key,worker-token} "$root/worker/"
# No published ports, no Supabase credentials, read-only mount, no external network.
docker run -d --name "mizan-ocr-$GITHUB_RUN_ID" --network "mizan-ocr-$GITHUB_RUN_ID" \
  --ip "$worker_ip" --user "$(id -u):$(id -g)" --cap-drop ALL --security-opt no-new-privileges \
  --read-only --tmpfs /tmp:rw,noexec,nosuid,size=64m --mount "type=bind,src=$root/worker,dst=/run/mizan-ocr,readonly" \
  mizan-ci-ocr:"$GITHUB_RUN_ID" >/dev/null
# Second isolated instance presents the same cert at an IP outside its SAN.
docker run -d --name "mizan-ocr-wrong-$GITHUB_RUN_ID" --network "mizan-ocr-$GITHUB_RUN_ID" \
  --ip "$wrong_ip" --user "$(id -u):$(id -g)" --cap-drop ALL --security-opt no-new-privileges \
  --read-only --tmpfs /tmp:rw,noexec,nosuid,size=64m --mount "type=bind,src=$root/worker,dst=/run/mizan-ocr,readonly" \
  mizan-ci-ocr:"$GITHUB_RUN_ID" >/dev/null
docker inspect --format '{{.State.Running}}' "mizan-ocr-wrong-$GITHUB_RUN_ID" | grep -qx true
docker inspect --format '{{.State.Running}}' "mizan-ocr-$GITHUB_RUN_ID" | grep -qx true
