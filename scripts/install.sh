#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

if [[ "${EUID}" -ne 0 ]]; then
    echo "Run this installer with sudo or as root." >&2
    exit 1
fi

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL_DIR="/usr/local/lib/nextdns-ddns"
CONFIG_DIR="/etc/nextdns-ddns"

install -d -m 0755 "$INSTALL_DIR"
install -d -m 0700 "$CONFIG_DIR"
install -m 0755 "$ROOT_DIR/src/nextdns-ddns.sh" "$INSTALL_DIR/nextdns-ddns.sh"
install -m 0644 "$ROOT_DIR/systemd/nextdns-ddns.service" /etc/systemd/system/nextdns-ddns.service
install -m 0644 "$ROOT_DIR/systemd/nextdns-ddns.timer" /etc/systemd/system/nextdns-ddns.timer

if [[ ! -e "$CONFIG_DIR/config" ]]; then
    install -m 0600 "$ROOT_DIR/config/config.example" "$CONFIG_DIR/config"
    echo "Created $CONFIG_DIR/config from the example template."
else
    chmod 0600 "$CONFIG_DIR/config"
    echo "Preserved existing configuration at $CONFIG_DIR/config."
fi

systemctl daemon-reload

cat <<EOF
Installation files are in place.

Next:
  1. Edit $CONFIG_DIR/config and paste your private NextDNS update URL.
  2. Validate it: $INSTALL_DIR/nextdns-ddns.sh --check-config
  3. Enable the timer: systemctl enable --now nextdns-ddns.timer
  4. Inspect logs: journalctl -u nextdns-ddns.service

The installer does not enable the timer automatically.
EOF
