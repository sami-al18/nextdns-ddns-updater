![NextDNS DDNS Updater Logo](nextdns-ddns-updater-logo.png.png)

# NextDNS DDNS Updater

![Linux](https://img.shields.io/badge/platform-Linux-blue)
![Bash](https://img.shields.io/badge/script-Bash-green)
![Docker](https://img.shields.io/badge/container-Docker-blue)
![License](https://img.shields.io/badge/license-MIT-yellow)

A small, dependency-light updater for the private NextDNS Linked IP URL. Designed for Linux servers, virtual machines, Docker environments, and homelabs.

> **v2.0 is under development.** Use the `develop/v2.0` branch for testing. The `main` branch remains the v1 line until v2 is reviewed and released.

## Features

- Keeps the NextDNS Linked IP association refreshed through your unique HTTPS update URL.
- Docker Compose deployment with a dedicated non-root user.
- Read-only container filesystem and dropped Linux capabilities.
- External configuration; no private update URL stored in the script or image.
- Successful-update health monitoring with a configurable freshness threshold.
- HTTP status validation, bounded timeouts, retries, and useful error codes.
- Advisory locking to prevent overlapping updater runs.
- Automatic restart when the container process exits.
- systemd timer deployment available as an alternative.
- Output to Docker logs or systemd journal, with optional file logging.
- Configuration validation mode that does not contact NextDNS.
- Automated Bash tests, ShellCheck, and GitHub Actions CI.

## Important: What this updater updates

This project updates the **NextDNS Linked IP association**. It does not configure DNS on your router or clients, manage profile-specific DoH/DoT endpoints, assign IPv6 addresses, or update a separate IPv6 record.

NextDNS uses different identification mechanisms depending on the DNS protocol. Linked IP is principally needed for legacy unencrypted DNS over IPv4; IPv6 and encrypted DNS use protocol-specific configuration identifiers.

See the [NextDNS explanation of Linked IP](https://help.nextdns.io/t/g9hmvan/what-is-linked-ip).

## Requirements

- Linux host (Debian / Ubuntu recommended).
- Docker Engine and Docker Compose plugin.
- Git.
- The private update URL generated in your NextDNS Setup page.

Treat the update URL as a secret. Anyone who obtains it may be able to refresh the Linked IP association for that URL. Do not commit it, paste it into public issues, or include it in screenshots.

## Docker Compose (recommended)

### 1. Clone the repository

```bash
git clone https://github.com/sami-al18/nextdns-ddns-updater.git
cd nextdns-ddns-updater
git switch develop/v2.0
```

### 2. Create the configuration group

The container runs as UID `10001` and receives the host configuration group's GID as a supplementary group.

Create the group if it does not already exist:

```bash
if ! getent group nextdns-ddns >/dev/null; then
    sudo groupadd --system nextdns-ddns
fi
```

### 3. Create the configuration

Create the protected configuration directory:

```bash
sudo install -d -o root -g nextdns-ddns -m 0750 \\
    /etc/nextdns-ddns
```

Install the example configuration only if one does not already exist:

```bash
if [ ! -e /etc/nextdns-ddns/config ]; then
    sudo install -o root -g nextdns-ddns -m 0640 \\
        config/config.example /etc/nextdns-ddns/config
fi
```

Edit the configuration:

```bash
sudoedit /etc/nextdns-ddns/config
```

Replace the placeholder with your complete private NextDNS update URL.

Ensure the configuration has the correct permissions:

```bash
sudo chown root:nextdns-ddns /etc/nextdns-ddns/config
sudo chmod 0640 /etc/nextdns-ddns/config
```

### 4. Configure the host group ID

Generate a local `.env` file containing the host's configuration group ID:

```bash
printf 'NEXTDNS_CONFIG_GID=%s\\n' \\
    "$(getent group nextdns-ddns | cut -d: -f3)" > .env

chmod 600 .env
```

The `.env` file is excluded from Git through `.gitignore`.

### 5. Build and start the container

```bash
docker compose --env-file .env \\
    -f docker/compose.yaml up -d --build
```

Check the container:

```bash
docker compose --env-file .env \\
    -f docker/compose.yaml ps
```

Inspect logs:

```bash
docker compose --env-file .env \\
    -f docker/compose.yaml logs -f
```

Inspect health:

```bash
docker inspect --format '{{.State.Health.Status}}' \\
    nextdns-ddns-updater
```

### 6. Docker security

The container uses the following security settings:

| Setting | Configuration |
|---|---|
| Container user | UID 10001 |
| Primary group | GID 10001 |
| Configuration access | Supplementary host group GID |
| Configuration mount | Read-only |
| Root filesystem | Read-only |
| Linux capabilities | All dropped |
| Privilege escalation | Disabled |
| Temporary storage | `/tmp` and `/run/lock` tmpfs |
| Restart policy | `unless-stopped` |

The private configuration is mounted from `/etc/nextdns-ddns/config` and is never copied into the image.

### 7. Health monitoring

The container records a timestamp whenever a NextDNS update succeeds.

The health-check script verifies that the most recent successful update occurred within the configured freshness threshold.

Default values:

| Setting | Default |
|---|---:|
| Update interval | 300 seconds |
| Maximum success age | 900 seconds |
| Health-check interval | 2 minutes |
| Health-check retries | 2 |

If no successful update occurs within the 15-minute threshold, Docker marks the container unhealthy.

An unhealthy container is not automatically restarted by Docker solely because of its health status. The restart policy handles container process exits.

### 8. Stop or remove the container

Stop and remove the container:

```bash
docker compose --env-file .env \\
    -f docker/compose.yaml down
```

Your configuration remains preserved at `/etc/nextdns-ddns/config`.

---

## Linux installation (systemd alternative)

Docker is the recommended deployment for v2.0. A systemd service and timer are also available.

Clone the repository and switch to the v2 branch as described above.

Install:

```bash
sudo bash scripts/install.sh
```

Edit the private configuration:

```bash
sudoedit /etc/nextdns-ddns/config
```

Validate without contacting NextDNS:

```bash
sudo /usr/local/lib/nextdns-ddns/nextdns-ddns.sh --check-config
```

Enable the five-minute timer:

```bash
sudo systemctl enable --now nextdns-ddns.timer
systemctl list-timers nextdns-ddns.timer
```

Inspect service logs:

```bash
sudo journalctl -u nextdns-ddns.service -f
```

The installer intentionally does not enable the timer automatically.

**Do not run the systemd timer and Docker deployment simultaneously.** They use separate lock files and can therefore perform duplicate scheduled updates.

### Optional file logging

By default, the updater writes to stderr, which systemd captures in the journal.

Optional file logging requires additional systemd write permissions and appropriate ownership of the log file. The repository includes a logrotate example at `logrotate-nextdns-ddns.txt`.

## Manual / cron use

The updater can also be run manually:

```bash
sudo /usr/local/lib/nextdns-ddns/nextdns-ddns.sh
```

Example five-minute root cron entry:

```cron
*/5 * * * * /usr/local/lib/nextdns-ddns/nextdns-ddns.sh --config /etc/nextdns-ddns/config
```

Do not run cron alongside Docker or the systemd timer unless you have a specific reason.

## Configuration reference

| Setting | Default | Description |
|---|---:|---|
| `NEXTDNS_UPDATE_URL` | Required | Complete private HTTPS update URL |
| `LOG_FILE` | Empty | Optional additional log file |
| `CURL_CONNECT_TIMEOUT` | `10` | Maximum connection time in seconds |
| `CURL_MAX_TIME` | `30` | Maximum total request time in seconds |
| `CURL_RETRIES` | `2` | Number of curl retries |
| `CURL_RETRY_DELAY` | `2` | Delay between retries in seconds |
| `CONFIG_FILE` | `/etc/nextdns-ddns/config` | Docker configuration path |
| `INTERVAL_SECONDS` | `300` | Docker update interval |
| `MAX_AGE_SECONDS` | `900` | Maximum age of the last successful update |
| `LAST_SUCCESS_FILE` | `/tmp/nextdns-ddns-last-success` | Docker success timestamp path |

The configuration is a trusted shell-style file. It must be protected from modification by untrusted users.

## Validation and tests

Validate configuration without making a request:

```bash
bash ./src/nextdns-ddns.sh \\
    --config /etc/nextdns-ddns/config --check-config
```

Run updater tests:

```bash
bash tests/test-updater.sh
```

Run health-check tests:

```bash
bash tests/test-healthcheck.sh
```

Run ShellCheck:

```bash
shellcheck -S warning \\
    src/nextdns-ddns.sh \\
    scripts/install.sh \\
    scripts/uninstall.sh \\
    docker/entrypoint.sh \\
    docker/healthcheck.sh \\
    tests/test-updater.sh \\
    tests/test-healthcheck.sh
```

Tests mock curl; they do not call your real NextDNS update URL.

GitHub Actions automatically validates Bash syntax, runs tests, checks ShellCheck, builds the Docker image, and validates Compose configuration.

## Uninstallation

For Docker:

```bash
docker compose --env-file .env \\
    -f docker/compose.yaml down
```

For systemd:

```bash
sudo bash scripts/uninstall.sh
```

The systemd uninstaller removes the updater and systemd units but preserves `/etc/nextdns-ddns/config`, the `nextdns-ddns` service account, and `/var/lib/nextdns-ddns`.

Remove the preserved configuration manually only when you no longer need the private URL.

## Project layout

```text
config/       Example configuration
src/          Updater implementation
scripts/      Linux install and uninstall helpers
systemd/      systemd service and timer
docker/       Docker image, entrypoint, health check and Compose deployment
tests/        Updater and health-check tests
docs/         Architecture notes
.github/      GitHub Actions CI
```

## License

MIT. See [LICENSE](LICENSE).
