#!/usr/bin/env bash
# Checks what a host does to the web build: the page and the engine files come back, the wasm has its type and is
# compressed, and nothing may be reused without asking. Needs only curl.
# Usage: tools/docker/check_headers.sh [url]     (default http://127.0.0.1:8080/; also the live site behind Cloudflare)
set -u
base="${1:-http://127.0.0.1:8080/}"
base="${base%/}"
fail=0

hdrs() { curl -sS -o /dev/null -D - -H 'Accept-Encoding: gzip' --max-time 60 "$base$1" | tr -d '\r'; }  # the response headers of one path
value() { grep -i "^$1:" <<<"$2" | head -1 | cut -d' ' -f2-; }  # one header's value
has() { grep -qiE "$1" <<<"$2"; }
check() { local what="$1"; shift; if "$@"; then echo "ok    $what"; else echo "FAIL  $what"; fail=1; fi; }

page="$(hdrs /)"
[ -n "$page" ] || { echo "FAIL  no answer from $base/"; exit 1; }
wasm="$(hdrs /index.wasm)"
pck="$(hdrs /index.pck)"
check "/ answers 200" has '^HTTP/[0-9.]+ 200' "$page"
check "index.wasm answers 200" has '^HTTP/[0-9.]+ 200' "$wasm"
check "index.pck answers 200" has '^HTTP/[0-9.]+ 200' "$pck"
check "index.wasm is application/wasm ($(value content-type "$wasm"))" has '^application/wasm' "$(value content-type "$wasm")"
check "index.wasm is compressed on the way ($(value content-encoding "$wasm"))" has 'gzip|br|zstd' "$(value content-encoding "$wasm")"
check "index.html is revalidated before reuse (cache-control: $(value cache-control "$page"))" has 'no-cache|no-store|max-age=0|must-revalidate' "$(value cache-control "$page")"
check "index.pck is revalidated before reuse (cache-control: $(value cache-control "$pck"))" has 'no-cache|no-store|max-age=0|must-revalidate' "$(value cache-control "$pck")"
for h in "$page" "$wasm" "$pck"; do
	if has '^cf-cache-status:' "$h"; then echo "info  cf-cache-status: $(value cf-cache-status "$h")"; fi
done
[ "$fail" -eq 0 ] && echo "HEADERS PASS" || echo "HEADERS FAIL"
exit "$fail"
