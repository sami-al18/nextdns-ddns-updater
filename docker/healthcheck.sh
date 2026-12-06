#!/usr/bin/env bash
set -Eeuo pipefail

LAST_SUCCESS_FILE="${LAST_SUCCESS_FILE:-/tmp/nextdns-ddns-last-success}"
MAX_AGE_SECONDS="${MAX_AGE_SECONDS:-900}"

if [[ ! "$MAX_AGE_SECONDS" =~ ^[1-9][0-9]*$ ]]; then
    echo "MAX_AGE_SECONDS must be a positive integer" >&2
    exit 1
fi

if [[ ! -r "$LAST_SUCCESS_FILE" ]]; then
    echo "No successful NextDNS update recorded yet" >&2
    exit 1
fi

last_success="$(cat "$LAST_SUCCESS_FILE")"

if [[ ! "$last_success" =~ ^[0-9]+$ ]]; then
    echo "Invalid NextDNS success timestamp" >&2
    exit 1
fi

now="$(date +%s)"
age=$((now - last_success))

if ((age < 0)); then
    echo "Success timestamp is in the future" >&2
    exit 1
fi

if ((age > MAX_AGE_SECONDS)); then
    echo "Last successful NextDNS update was ${age}s ago (limit: ${MAX_AGE_SECONDS}s)" >&2
    exit 1
fi

echo "Last successful NextDNS update was ${age}s ago"
