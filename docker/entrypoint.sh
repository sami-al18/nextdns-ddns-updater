#!/usr/bin/env bash
set -Eeuo pipefail

CONFIG_FILE="${CONFIG_FILE:-/etc/nextdns-ddns/config}"
INTERVAL_SECONDS="${INTERVAL_SECONDS:-300}"
LAST_SUCCESS_FILE="${LAST_SUCCESS_FILE:-/tmp/nextdns-ddns-last-success}"

if [[ ! "$INTERVAL_SECONDS" =~ ^[1-9][0-9]*$ ]]; then
    echo "INTERVAL_SECONDS must be a positive integer" >&2
    exit 64
fi

/usr/local/bin/nextdns-ddns.sh --config "$CONFIG_FILE" --check-config

while true; do
    if /usr/local/bin/nextdns-ddns.sh --config "$CONFIG_FILE"; then
        # Update the health marker atomically after a successful request.
        date +%s > "${LAST_SUCCESS_FILE}.tmp"
        mv -f "${LAST_SUCCESS_FILE}.tmp" "$LAST_SUCCESS_FILE"
    else
        echo "NextDNS update failed; will retry on the next interval." >&2
    fi

    sleep "$INTERVAL_SECONDS"
done
