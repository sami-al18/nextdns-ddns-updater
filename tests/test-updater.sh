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

bash -n "$SCRIPT" || fail "bash syntax"
pass "bash syntax"

cat >"$TMP_DIR/good.conf" <<EOF
NEXTDNS_UPDATE_URL="https://link-ip.nextdns.io/exampleToken123"
LOG_FILE="$TMP_DIR/updater.log"
CURL_CONNECT_TIMEOUT="3"
CURL_MAX_TIME="5"
CURL_RETRIES="0"
CURL_RETRY_DELAY="1"
EOF

"$SCRIPT" --config "$TMP_DIR/good.conf" --check-config >/dev/null 2>&1 || fail "valid config"
pass "valid configuration accepted"

cat >"$TMP_DIR/bad.conf" <<EOF
NEXTDNS_UPDATE_URL="http://link-ip.nextdns.io/not-secure"
EOF

if "$SCRIPT" --config "$TMP_DIR/bad.conf" --check-config >/dev/null 2>&1; then
    fail "insecure URL rejected"
fi
pass "non-HTTPS URL rejected"

cat >"$TMP_DIR/missing.conf" <<EOF
LOG_FILE="$TMP_DIR/updater.log"
EOF

if "$SCRIPT" --config "$TMP_DIR/missing.conf" --check-config >/dev/null 2>&1; then
    fail "missing URL rejected"
fi
pass "missing update URL rejected"

if "$SCRIPT" --unknown >/dev/null 2>&1; then
    fail "unknown option rejected"
fi
pass "unknown option rejected"

printf '\nAll local tests passed.\n'
