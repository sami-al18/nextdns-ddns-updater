# Architecture

The updater is a small scheduled client. It reads a private URL from a protected configuration file, sends an HTTPS request to NextDNS, validates the HTTP result, and logs the outcome.

```text
Linux host / container
  |
  | systemd timer / Docker interval / cron
  v
NextDNS DDNS updater
  |
  | HTTPS request to the private link-ip URL
  v
NextDNS Linked IP service
  |
  v
Linked IP association refreshed
```

## Address and protocol scope

The updater refreshes the Linked IP association; it does not configure a DNS resolver on the router or client devices. NextDNS uses protocol-specific identifiers for encrypted DNS and its IPv6 resolver configuration. Linked IP is principally associated with legacy unencrypted DNS over IPv4.

## Security boundaries

- Store the complete update URL in `/etc/nextdns-ddns/config`, owned by `root:nextdns-ddns` with mode `0640`.
- Run the systemd updater as the dedicated, unprivileged `nextdns-ddns` account.
- Keep that configuration file out of source control and container image layers.
- Pass the URL to curl through standard input so it does not appear in curl's command-line arguments.
- Use HTTPS, bounded timeouts, retries, HTTP response validation, and a process lock.
- Never print the private update URL to logs.
