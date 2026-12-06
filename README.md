# NextDNS DDNS Updater

![Linux](https://img.shields.io/badge/platform-Linux-blue)
![Bash](https://img.shields.io/badge/script-Bash-green)
![Docker](https://img.shields.io/badge/container-Docker-blue)
![License](https://img.shields.io/badge/license-MIT-yellow)

A small, dependency-light updater for the private NextDNS Linked IP URL. It is designed for Linux servers, virtual machines, containers, and homelabs.

> **v2.0 is under development.** Use the `develop/v2.0` branch for testing. The `main` branch remains the v1 line until v2 is reviewed and released.

## Features

- Keeps the NextDNS Linked IP association refreshed through your unique HTTPS update URL.
- External configuration; no private update URL stored in the script or image.
- HTTP status validation, bounded timeouts, retries, and useful error codes.
- Advisory lock to prevent overlapping updater runs.
- systemd timer and Docker Compose deployment options.
- Output to systemd journal / Docker logs, with optional file logging.
- Configuration validation mode that does not contact NextDNS.
- Shell tests and GitHub Actions CI.

## Important: what this updater updates

This project updates the **NextDNS Linked IP association**. It does not configure DNS on your router or clients, manage profile-specific DoH/DoT endpoints, assign IPv6 addresses, or update a separate IPv6 record.

NextDNS uses different identification mechanisms depending on the DNS protocol. Linked IP is principally needed for legacy unencrypted DNS over IPv4; IPv6 and encrypted DNS use protocol-specific configuration identifiers. See the [NextDNS explanation of Linked IP](https://help.nextdns.io/t/g9hmvan/what-is-linked-ip).

## Requirements

- Linux (Debian / Ubuntu recommended), or Docker Engine with the Compose plugin.
- Bash, curl, and `flock` (provided by util-linux on many Linux distributions).
- The private update URL generated in your NextDNS Setup page.

Treat the update URL as a secret. Anyone who obtains it may be able to refresh the Linked IP association for that URL. Do not commit it, paste it into public issues, or include it in screenshots.

## Linux installation (systemd)

Clone the repository:

```bash
git clone https://github.com/sami-al18/nextdns-ddns-updater.git
cd nextdns-ddns-updater
git switch develop/v2.0
```

Install the files:

```bash
sudo bash scripts/install.sh
```

Edit the private configuration:

```bash
sudoedit /etc/nextdns-ddns/config
```

Replace the placeholder with the complete URL copied from NextDNS. Keep the file restricted:

```bash
sudo chown root:nextdns-ddns /etc/nextdns-ddns/config
sudo chmod 640 /etc/nextdns-ddns/config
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

The installer intentionally does not enable the timer. Configure and validate the private URL first.

### Optional file logging

### Optional file logging

By default, the updater writes to stderr, which systemd captures in the journal. This is the recommended configuration.

Optional file logging requires additional systemd write permissions and appropriate ownership of the log file. If enabled, configure the service's `ReadWritePaths` and ensure the `nextdns-ddns` account can append to the log file. The repository includes a logrotate example at `logrotate-nextdns-ddns.txt`.

## Docker Compose

Create a local config file and secure it:

```bash
cp config/config.example config/config
chmod 600 config/config
```

Edit `config/config` and replace the placeholder URL. Then build and start:

```bash
docker compose -f docker/compose.yaml up -d --build
docker compose -f docker/compose.yaml logs -f
```

The container checks configuration at startup, then calls the updater every 300 seconds. Change `INTERVAL_SECONDS` in `docker/compose.yaml` to adjust the interval. The config is mounted read-only and is not baked into the image.

Stop the container:

```bash
docker compose -f docker/compose.yaml down
```

## Manual / cron use

After installing the project files and creating `/etc/nextdns-ddns/config`, run:

```bash
sudo /usr/local/lib/nextdns-ddns/nextdns-ddns.sh
```

Example five-minute root cron entry:

```cron
*/5 * * * * /usr/local/lib/nextdns-ddns/nextdns-ddns.sh --config /etc/nextdns-ddns/config
```

Do not run cron and the systemd timer simultaneously unless you have a specific reason; the lock prevents overlapping runs but duplicate schedules are unnecessary.

## Configuration reference

| Setting | Default | Description |
|---|---:|---|
| `NEXTDNS_UPDATE_URL` | required | Complete private HTTPS update URL from NextDNS |
| `LOG_FILE` | empty | Optional additional log file; empty logs to stderr only |
| `CURL_CONNECT_TIMEOUT` | `10` | Maximum connection time in seconds |
| `CURL_MAX_TIME` | `30` | Maximum total request time in seconds |
| `CURL_RETRIES` | `2` | Number of curl retries |
| `CURL_RETRY_DELAY` | `2` | Delay between retries in seconds |

The config is a trusted shell-style file. It must be owned by the service administrator and not writable by untrusted users.

## Validation and tests

Validate configuration without making a request:

```bash
bash ./src/nextdns-ddns.sh --config config/config --check-config
```

Run the local test suite:

```bash
bash tests/test-updater.sh
```

Run ShellCheck:

```bash
shellcheck -S warning src/nextdns-ddns.sh scripts/install.sh scripts/uninstall.sh tests/test-updater.sh
```

Tests mock curl; they do not call your real NextDNS update URL.

## Uninstallation

```bash
sudo bash scripts/uninstall.sh
```

The uninstaller removes the installed updater and systemd units but deliberately preserves `/etc/nextdns-ddns/config`. Remove that file manually only when you no longer need the secret URL.

Run `sudo bash scripts/uninstall.sh` to remove the updater and systemd units. The uninstaller preserves the configuration, service account, and state directory. Remove them manually only when you are certain they are no longer needed.

## Project layout

```text
config/       Example configuration
src/          Updater implementation
scripts/      Linux install and uninstall helpers
systemd/      systemd service and timer
docker/       Docker image and Compose deployment
tests/        Local tests with mocked HTTP responses
docs/         Architecture notes
.github/      GitHub Actions CI
```

## License

MIT. See [LICENSE](LICENSE).
