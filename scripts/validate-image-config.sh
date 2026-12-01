#!/usr/bin/env bash
set -euo pipefail

profile=$1
image=$2
platform=${3:-linux/amd64}
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
run=(docker run --rm --network none --platform "$platform")

case "$profile" in
  frpc|frps)
    "${run[@]}" --entrypoint /usr/local/bin/frp \
      -v "$root/frp/$profile.toml:/etc/frp/config.toml:ro" \
      "$image" verify -c /etc/frp/config.toml
    ;;
  webdav)
    password_hash=$("${run[@]}" --entrypoint caddy "$image" hash-password --plaintext ci-example-password)
    # The DNS module validates the token format during provisioning. This check runs offline.
    "${run[@]}" --entrypoint caddy \
      -e CLOUDFLARE_API_TOKEN=0000000000000000000000000000000000000000 -e WEBDAV_USERNAME=ci \
      -e "WEBDAV_PASSWORD_HASH=$password_hash" \
      -v "$root/caddy/variants/webdav/Caddyfile:/etc/caddy/Caddyfile:ro" \
      "$image" validate --config /etc/caddy/Caddyfile --adapter caddyfile
    ;;
  coredns)
    container=$("${run[@]}" -d -v "$root/coredns/Corefile:/etc/coredns/Corefile:ro" "$image")
    trap 'docker rm -f "$container" >/dev/null 2>&1 || true' EXIT
    for ((attempt = 0; attempt < 10; attempt++)); do
      if docker exec "$container" nslookup -type=A home.example.com 127.0.0.1 | grep -F '192.168.1.10'; then
        exit 0
      fi
      sleep 1
    done
    docker logs "$container"
    exit 1
    ;;
  xray)
    "${run[@]}" --entrypoint /usr/local/bin/xray "$image" version
    "${run[@]}" --entrypoint sh "$image" -ec \
      'test -s /usr/local/share/xray/geoip.dat; test -s /usr/local/share/xray/geosite.dat'
    "${run[@]}" -i --entrypoint /usr/local/bin/xray "$image" run -test -config stdin: <<'JSON'
{"inbounds":[{"listen":"127.0.0.1","port":1080,"protocol":"socks"}],"outbounds":[{"tag":"direct","protocol":"freedom"}],"routing":{"rules":[{"type":"field","ip":["geoip:private"],"outboundTag":"direct"},{"type":"field","domain":["geosite:cn"],"outboundTag":"direct"}]}}
JSON
    ;;
  *)
    echo "Unknown configuration profile: $profile" >&2
    exit 2
    ;;
esac
