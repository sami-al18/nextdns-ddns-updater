FROM alpine:3.23

RUN apk add --no-cache bash curl util-linux \
    && addgroup -g 10001 -S nextdns-ddns \
    && adduser -u 10001 -S -D -H \
       -G nextdns-ddns nextdns-ddns \
    && mkdir -p /run/lock /tmp \
    && chown 10001:10001 /run/lock /tmp

COPY src/nextdns-ddns.sh /usr/local/bin/nextdns-ddns.sh
COPY docker/entrypoint.sh /usr/local/bin/entrypoint.sh
COPY docker/healthcheck.sh /usr/local/bin/healthcheck.sh

RUN chmod 0755 \
    /usr/local/bin/nextdns-ddns.sh \
    /usr/local/bin/entrypoint.sh \
    /usr/local/bin/healthcheck.sh

ENV CONFIG_FILE=/etc/nextdns-ddns/config
ENV INTERVAL_SECONDS=300
ENV MAX_AGE_SECONDS=900

USER 10001:10001

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
