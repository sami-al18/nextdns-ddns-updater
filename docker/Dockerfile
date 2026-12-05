FROM alpine:3.23

RUN apk add --no-cache bash curl util-linux \
    && mkdir -p /run/lock

COPY src/nextdns-ddns.sh /usr/local/bin/nextdns-ddns.sh
RUN chmod 0755 /usr/local/bin/nextdns-ddns.sh

ENV CONFIG_FILE=/etc/nextdns-ddns/config
ENV INTERVAL_SECONDS=300

CMD ["/bin/bash", "-c", "set -euo pipefail; [[ \"$INTERVAL_SECONDS\" =~ ^[1-9][0-9]*$ ]] || { echo 'INTERVAL_SECONDS must be a positive integer' >&2; exit 64; }; /usr/local/bin/nextdns-ddns.sh --config \"$CONFIG_FILE\" --check-config; while true; do /usr/local/bin/nextdns-ddns.sh --config \"$CONFIG_FILE\" || echo 'NextDNS update failed; will retry on the next interval.' >&2; sleep \"$INTERVAL_SECONDS\"; done"]
