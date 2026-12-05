#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT_DIR/src/nextdns-ddns.sh"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() { printf 'not ok - %s\n' "$*" >&2; exit 1; }
pass() { printf 'ok - %s\n' "$*"; }

command -v bash >/dev/null
command -v curl >/dev/null
command -v flock >/dev/null

bash -n "$SCRIPT" || fail "updater Bash syntax"
bash -n "$0" || fail "test Bash syntax"
pass "Bash syntax"

mkdir -p "$TMP_DIR/bin"
cat >"$TMP_DIR/bin/curl" <<'MOCK_CURL'
#!/usr/bin/env bash
set -eu
printf '%s\n' "$*" >"${MOCK_ARGS_FILE:-/dev/null}"
output_file=""
while (($#)); do
    case "$1" in
        --output) output_file="$2"; shift 2 ;;
        --write-out) shift 2 ;;
        *) shift ;;
    esac
done
[[ -n "$output_file" ]] || exit 90
printf '%s' "${MOCK_RESPONSE:-mock response}" >"$output_file"
printf '%s' "${MOCK_HTTP_STATUS:-200}"
exit "${MOCK_CURL_EXIT:-0}"
MOCK_CURL
chmod 0755 "$TMP_DIR/bin/curl"

cat >"$TMP_DIR/good.conf" <<EOF
NEXTDNS_UPDATE_URL="https://link-ip.nextdns.io/exampleProfile/exampleRandom"
LOG_FILE="$TMP_DIR/updater.log"
CURL_CONNECT_TIMEOUT="3"
CURL_MAX_TIME="5"
CURL_RETRIES="0"
CURL_RETRY_DELAY="1"
EOF

if ! bash "$SCRIPT" --config "$TMP_DIR/good.conf" --check-config >"$TMP_DIR/config-check.out" 2>&1; then
    cat "$TMP_DIR/config-check.out" >&2
    fail "valid two-component URL"
fi
pass "valid NextDNS configuration accepted"

cat >"$TMP_DIR/bad.conf" <<EOF
NEXTDNS_UPDATE_URL="http://link-ip.nextdns.io/not-secure"
EOF
if bash "$SCRIPT" --config "$TMP_DIR/bad.conf" --check-config >/dev/null 2>&1; then
    fail "insecure URL rejected"
fi
pass "non-HTTPS URL rejected"

cat >"$TMP_DIR/wrong-host.conf" <<EOF
NEXTDNS_UPDATE_URL="https://example.com/private-token"
EOF
if bash "$SCRIPT" --config "$TMP_DIR/wrong-host.conf" --check-config >/dev/null 2>&1; then
    fail "wrong host rejected"
fi
pass "non-NextDNS host rejected"

cat >"$TMP_DIR/query-string.conf" <<EOF
NEXTDNS_UPDATE_URL="https://link-ip.nextdns.io/token?debug=true"
EOF
if bash "$SCRIPT" --config "$TMP_DIR/query-string.conf" --check-config >/dev/null 2>&1; then
    fail "query string rejected"
fi
pass "unexpected URL query string rejected"

cat >"$TMP_DIR/missing.conf" <<EOF
LOG_FILE="$TMP_DIR/updater.log"
EOF
if bash "$SCRIPT" --config "$TMP_DIR/missing.conf" --check-config >/dev/null 2>&1; then
    fail "missing URL rejected"
fi
pass "missing update URL rejected"

if bash "$SCRIPT" --unknown >/dev/null 2>&1; then
    fail "unknown option rejected"
fi
pass "unknown option rejected"

if ! PATH="$TMP_DIR/bin:$PATH" LOCK_FILE="$TMP_DIR/success.lock" \
    MOCK_HTTP_STATUS="200" MOCK_RESPONSE="updated" MOCK_ARGS_FILE="$TMP_DIR/curl.args" \
    bash "$SCRIPT" --config "$TMP_DIR/good.conf" >"$TMP_DIR/success.out" 2>&1; then
    fail "HTTP 200 should succeed"
fi
grep -q "SUCCESS.*HTTP 200" "$TMP_DIR/success.out" || fail "success status logged"
if grep -q "exampleProfile" "$TMP_DIR/success.out" || grep -q "exampleProfile" "$TMP_DIR/curl.args"; then
    fail "private update URL leaked to output or curl arguments"
fi
pass "successful HTTP response handled without leaking URL in output or process arguments"

if PATH="$TMP_DIR/bin:$PATH" LOCK_FILE="$TMP_DIR/http-error.lock" \
    MOCK_HTTP_STATUS="503" MOCK_RESPONSE="service unavailable" \
    bash "$SCRIPT" --config "$TMP_DIR/good.conf" >"$TMP_DIR/http-error.out" 2>&1; then
    fail "HTTP 503 should fail"
fi
grep -q "HTTP 503" "$TMP_DIR/http-error.out" || fail "HTTP error status logged"
pass "HTTP error response returns failure"

if PATH="$TMP_DIR/bin:$PATH" LOCK_FILE="$TMP_DIR/curl-error.lock" \
    MOCK_HTTP_STATUS="000" MOCK_CURL_EXIT="7" MOCK_RESPONSE="connection refused" \
    bash "$SCRIPT" --config "$TMP_DIR/good.conf" >"$TMP_DIR/curl-error.out" 2>&1; then
    fail "curl transport error should fail"
else
    curl_status=$?
    [[ "$curl_status" -eq 7 ]] || fail "curl exit code propagated"
fi
pass "curl transport error propagated"

printf '\nAll updater tests passed.\n'
