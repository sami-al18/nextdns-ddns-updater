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

SERVICE_USER="nextdns-ddns"
SERVICE_GROUP="nextdns-ddns"
STATE_DIR="/var/lib/nextdns-ddns"

# Create the service group if it does not exist.
if ! getent group "$SERVICE_GROUP" >/dev/null; then
    groupadd --system "$SERVICE_GROUP"
fi

# Create the service account if it does not exist.
if ! getent passwd "$SERVICE_USER" >/dev/null; then
    useradd --system \
        --gid "$SERVICE_GROUP" \
        --home-dir "$STATE_DIR" \
        --create-home \
        --shell /usr/sbin/nologin \
        "$SERVICE_USER"
fi

# Create writable state and lock directories.
install -d -o "$SERVICE_USER" -g "$SERVICE_GROUP" -m 0750 \
    "$STATE_DIR" \
    "$STATE_DIR/lock"

install -d -m 0755 "$INSTALL_DIR"
install -d -o root -g nextdns-ddns -m 0750 "$CONFIG_DIR"
install -m 0755 "$ROOT_DIR/src/nextdns-ddns.sh" "$INSTALL_DIR/nextdns-ddns.sh"
install -m 0644 "$ROOT_DIR/systemd/nextdns-ddns.service" /etc/systemd/system/nextdns-ddns.service
install -m 0644 "$ROOT_DIR/systemd/nextdns-ddns.timer" /etc/systemd/system/nextdns-ddns.timer

if [[ ! -e "$CONFIG_DIR/config" ]]; then
    install -o root -g nextdns-ddns -m 0640 "$ROOT_DIR/config/config.example" "$CONFIG_DIR/config"
    echo "Created $CONFIG_DIR/config from the example template."
else
    chown root:nextdns-ddns "$CONFIG_DIR/config"
    chmod 0640 "$CONFIG_DIR/config"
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
