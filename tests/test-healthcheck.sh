#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT_DIR/docker/healthcheck.sh"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
    echo "not ok - $*" >&2
    exit 1
}

pass() {
    echo "ok - $*"
}

export LAST_SUCCESS_FILE="$TMP_DIR/last-success"
export MAX_AGE_SECONDS=900

bash -n "$SCRIPT" || fail "health-check Bash syntax"
pass "health-check Bash syntax"

# Recent successful update.
date +%s > "$LAST_SUCCESS_FILE"

if "$SCRIPT" >/dev/null 2>&1; then
    pass "recent successful update accepted"
else
    fail "recent successful update rejected"
fi

# Missing timestamp.
rm -f "$LAST_SUCCESS_FILE"

if "$SCRIPT" >/dev/null 2>&1; then
    fail "missing timestamp rejected"
fi
pass "missing timestamp rejected"

# Expired timestamp.
date -d '20 minutes ago' +%s > "$LAST_SUCCESS_FILE"

if "$SCRIPT" >/dev/null 2>&1; then
    fail "expired timestamp rejected"
fi
pass "expired timestamp rejected"

# Invalid timestamp.
printf 'not-a-timestamp\n' > "$LAST_SUCCESS_FILE"

if "$SCRIPT" >/dev/null 2>&1; then
    fail "invalid timestamp rejected"
fi
pass "invalid timestamp rejected"

# Future timestamp.
date -d '5 minutes' +%s > "$LAST_SUCCESS_FILE"

if "$SCRIPT" >/dev/null 2>&1; then
    fail "future timestamp rejected"
fi
pass "future timestamp rejected"

printf '\nAll health-check tests passed.\n'
