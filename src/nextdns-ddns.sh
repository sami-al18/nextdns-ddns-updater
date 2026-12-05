#!/usr/bin/env bash
#
# NextDNS DDNS Updater
# Updates the NextDNS Linked IP using the unique URL provided by NextDNS.
#
set -Eeuo pipefail
IFS=$'\n\t'

readonly DEFAULT_CONFIG_FILE="/etc/nextdns-ddns/config"
readonly SCRIPT_NAME="${0##*/}"

log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S %z')"

    printf '%s [%s] %s\n' "$timestamp" "$level" "$message" >&2

    if [[ -n "${LOG_FILE:-}" ]]; then
        local log_dir
        log_dir="$(dirname -- "$LOG_FILE")"
        if [[ -d "$log_dir" && -w "$log_dir" ]]; then
            printf '%s [%s] %s\n' "$timestamp" "$level" "$message" >>"$LOG_FILE" 2>/dev/null || true
        fi
    fi
}

die() {
    log ERROR "$*"
    exit 1
}

usage() {
    cat <<EOF
Usage: $SCRIPT_NAME [--config PATH] [--check-config] [--help]

Options:
  -c, --config PATH  Configuration file (default: $DEFAULT_CONFIG_FILE)
      --check-config Validate configuration without contacting NextDNS
  -h, --help         Show this help
EOF
}

config_file="$DEFAULT_CONFIG_FILE"
check_config=0

while (($#)); do
    case "$1" in
        -c|--config)
            (($# >= 2)) || die "Missing path after $1"
            config_file="$2"
            shift 2
            ;;
        --check-config)
            check_config=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "Unknown argument: $1 (use --help)"
            ;;
    esac
done

[[ -r "$config_file" ]] || die "Configuration file is not readable: $config_file"

# This is a trusted shell-style config file. Restrict it to the service
# account (normally root) with mode 0600; never source untrusted files.
# shellcheck source=/dev/null
source "$config_file"

: "${NEXTDNS_UPDATE_URL:?NEXTDNS_UPDATE_URL is required in $config_file}"

# NextDNS update links may have one or two opaque path components.
# Reject alternate hosts, cleartext HTTP, query strings, and fragments.
if [[ ! "$NEXTDNS_UPDATE_URL" =~ ^https://link-ip\.nextdns\.io/[A-Za-z0-9_-]+(/[A-Za-z0-9_-]+)?$ ]]; then
    die "NEXTDNS_UPDATE_URL must be the complete HTTPS NextDNS link-ip URL"
fi
[[ "$NEXTDNS_UPDATE_URL" != *"YOUR_TOKEN"* ]] || die "Replace the example URL with your private NextDNS update URL"

LOG_FILE="${LOG_FILE:-}"
CURL_CONNECT_TIMEOUT="${CURL_CONNECT_TIMEOUT:-10}"
CURL_MAX_TIME="${CURL_MAX_TIME:-30}"
CURL_RETRIES="${CURL_RETRIES:-2}"
CURL_RETRY_DELAY="${CURL_RETRY_DELAY:-2}"

for setting in CURL_CONNECT_TIMEOUT CURL_MAX_TIME CURL_RETRIES CURL_RETRY_DELAY; do
    value="${!setting}"
    [[ "$value" =~ ^[0-9]+$ ]] || die "$setting must be a non-negative integer"
done

((CURL_CONNECT_TIMEOUT > 0)) || die "CURL_CONNECT_TIMEOUT must be greater than zero"
((CURL_MAX_TIME > 0)) || die "CURL_MAX_TIME must be greater than zero"

command -v curl >/dev/null 2>&1 || die "curl is required but was not found"
command -v flock >/dev/null 2>&1 || die "flock is required but was not found"

if ((check_config)); then
    log INFO "Configuration is valid"
    exit 0
fi

lock_file="${LOCK_FILE:-/run/lock/nextdns-ddns.lock}"
lock_dir="$(dirname -- "$lock_file")"
[[ -d "$lock_dir" && -w "$lock_dir" ]] || die "Lock directory is not writable: $lock_dir"

exec 9>"$lock_file" || die "Unable to open lock file: $lock_file"
if ! flock -n 9; then
    log INFO "Another updater instance is running; skipping this run"
    exit 0
fi

response_file="$(mktemp)"
trap 'rm -f "$response_file"' EXIT

if http_status="$(
    printf 'url = "%s"\n' "$NEXTDNS_UPDATE_URL" | \
        curl --config - --silent --show-error \
            --connect-timeout "$CURL_CONNECT_TIMEOUT" \
            --max-time "$CURL_MAX_TIME" \
            --retry "$CURL_RETRIES" \
            --retry-delay "$CURL_RETRY_DELAY" \
            --retry-connrefused \
            --output "$response_file" \
            --write-out '%{http_code}'
)"; then
    response="$(<"$response_file")"
    case "$http_status" in
        2??)
            # The update URL contains a private token and must never be logged.
            log SUCCESS "NextDNS Linked IP update accepted (HTTP $http_status)"
            [[ -z "$response" ]] || log INFO "NextDNS response: $response"
            ;;
        *)
            log ERROR "NextDNS returned HTTP $http_status"
            [[ -z "$response" ]] || log ERROR "Response: $response"
            exit 1
            ;;
    esac
else
    curl_status=$?
    response="$(<"$response_file")"
    log ERROR "Request failed (curl exit $curl_status)"
    [[ -z "$response" ]] || log ERROR "Response: $response"
    exit "$curl_status"
fi
