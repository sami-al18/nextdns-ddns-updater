#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

if [[ "${EUID}" -ne 0 ]]; then
    echo "Run this uninstaller with sudo or as root." >&2
    exit 1
fi

systemctl disable --now nextdns-ddns.timer 2>/dev/null || true
rm -f /etc/systemd/system/nextdns-ddns.timer /etc/systemd/system/nextdns-ddns.service
rm -rf /usr/local/lib/nextdns-ddns
systemctl daemon-reload
systemctl reset-failed nextdns-ddns.service 2>/dev/null || true

echo "Updater and systemd units removed."
echo "Configuration was preserved at /etc/nextdns-ddns/config."
echo "Remove that directory manually only if you no longer need the private update URL."
