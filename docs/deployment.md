# Running Choreban at home

The Household runs one Choreban server on a machine at home ([ADR 0001](./adr/0001-one-server-per-household.md), [ADR 0003](./adr/0003-self-hosted-server.md)). The server is a single Go program. It serves the JSON API under `/api` and the Flutter web app at `/`, and it keeps all data in one SQLite file. Any always-on machine will do: a Raspberry Pi, a spare laptop, a NAS that runs Linux, or a Mac.

Choreban has no sign-in. Anyone who can reach the server can read and change every Chore ([ADR 0002](./adr/0002-no-sign-in-trusted-network.md)). Keep it on the home network, and use Tailscale to reach it from outside.

## 1. Build

On a development machine with Go (and Flutter, for the web app) installed, run this from the repository root:

```sh
scripts/build.sh            # writes dist/
```

The script:

1. runs `flutter build web --release` in `app/`, if `app/` exists and `flutter` is installed (set `CHOREBAN_SKIP_FLUTTER=1` to skip this and use whatever is already in `app/build/web`);
2. builds the server binary into `dist/choreban`;
3. copies the web build from `app/build/web` into `dist/web`. If there is no web build, it prints a warning and the server shows a placeholder page at `/`.

The result is everything the home machine needs:

```
dist/
  choreban    the server
  web/        the web app it serves
```

The server is pure Go (no cgo), so you can build it for another machine by setting `GOOS` and `GOARCH`:

```sh
GOOS=linux GOARCH=arm64 scripts/build.sh   # 64-bit Raspberry Pi OS
GOOS=linux GOARCH=amd64 scripts/build.sh   # a typical Linux PC
```

The script's own test is `scripts/build_test.sh`.

## 2. Configuration

Each setting can be a command-line flag or an environment variable. Flags take priority.

| Flag | Environment variable | Default | Meaning |
| --- | --- | --- | --- |
| `-addr` | `CHOREBAN_ADDR` | `:8080` | Address and port to listen on. |
| `-db` | `CHOREBAN_DB` | `choreban.db` (in the working directory) | Path to the SQLite file. It is created, and kept up to date, when the server starts. |
| `-timezone` | `CHOREBAN_TIMEZONE` | the machine's timezone | The Household's timezone as an IANA name, e.g. `America/New_York`. It decides when a Due date has passed and when Chores move to History. Set it explicitly so it doesn't change if the machine's settings do. |
| `-web` | `CHOREBAN_WEB` | none (placeholder page) | Directory of the Flutter web build, e.g. `dist/web`. The server won't start if it is set but missing. |
| `-dev-cors` | `CHOREBAN_DEV_CORS` | none | **Development only; never set on the home server.** See [development.md](development.md). |

To try it out:

```sh
dist/choreban -db ./choreban.db -timezone America/New_York -web dist/web
# open http://localhost:8080
```

## 3. Install on the home machine

Copy `dist/` to the home machine and put the pieces in fixed places. These steps use:

- `/opt/choreban/choreban`: the server binary
- `/opt/choreban/web/`: the web build
- `/var/lib/choreban/choreban.db`: **the SQLite file holding all the Household's data**

```sh
sudo mkdir -p /opt/choreban /var/lib/choreban
sudo cp -R dist/choreban dist/web /opt/choreban/
```

To upgrade later, stop the service, replace `/opt/choreban`, and start it again. The database is updated automatically on start; leave `/var/lib/choreban` alone.

### Linux (systemd)

Create a user for the service, so it only has access to its own data:

```sh
sudo useradd --system --no-create-home --shell /usr/sbin/nologin choreban
sudo chown choreban:choreban /var/lib/choreban
```

Create `/etc/systemd/system/choreban.service`:

```ini
[Unit]
Description=Choreban server
After=network-online.target
Wants=network-online.target

[Service]
User=choreban
Group=choreban
ExecStart=/opt/choreban/choreban
Environment=CHOREBAN_ADDR=:8080
Environment=CHOREBAN_DB=/var/lib/choreban/choreban.db
Environment=CHOREBAN_TIMEZONE=America/New_York
Environment=CHOREBAN_WEB=/opt/choreban/web
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

Change `CHOREBAN_TIMEZONE` to the Household's timezone. If you built without a web app, remove the `CHOREBAN_WEB` line. Then start it now and on every boot:

```sh
sudo systemctl daemon-reload
sudo systemctl enable --now choreban
systemctl status choreban          # check it is running
journalctl -u choreban -f          # follow its log
```

### macOS (launchd)

Use the same layout, but keep the data somewhere your user owns, e.g. `~/Library/Application Support/Choreban/choreban.db`. Create `/Library/LaunchDaemons/choreban.plist` (replace `YOU` with your macOS username):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>choreban</string>
  <key>UserName</key><string>YOU</string>
  <key>ProgramArguments</key>
  <array><string>/opt/choreban/choreban</string></array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>CHOREBAN_ADDR</key><string>:8080</string>
    <key>CHOREBAN_DB</key><string>/Users/YOU/Library/Application Support/Choreban/choreban.db</string>
    <key>CHOREBAN_TIMEZONE</key><string>America/New_York</string>
    <key>CHOREBAN_WEB</key><string>/opt/choreban/web</string>
  </dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardErrorPath</key><string>/Users/YOU/Library/Logs/choreban.log</string>
</dict>
</plist>
```

```sh
mkdir -p ~/Library/Application\ Support/Choreban
sudo launchctl bootstrap system /Library/LaunchDaemons/choreban.plist
```

Allow incoming connections for `choreban` if macOS asks, and turn off sleep for the machine (System Settings > Energy) so the server stays reachable.

### Docker Compose (instead of steps 1–3)

If the home machine runs Docker, `compose.yaml` at the repo root runs everything from the published image, `ghcr.io/a-mabe/choreban`. It holds the server and the web app, built for both `amd64` and `arm64` (Raspberry Pi), so the machine needs only Docker, not Flutter or Go. A GitHub workflow publishes a new `:latest` every time a change to the server or app lands on `main`. GitHub is only involved when you pull an image: the running server never contacts it, and you can always build the image yourself instead (step 2), so this keeps to [ADR 0003](./adr/0003-self-hosted-server.md).

1. Copy the repo to the home machine (for example with `git clone`; `compose.yaml` alone is enough if you won't build locally), and next to `compose.yaml` create a `.env` file with the Household's timezone:

   ```sh
   CHOREBAN_TIMEZONE=Europe/London
   # CHOREBAN_PORT=8080      # optional: the port on the home machine
   ```

   The timezone is required. A container's clock is UTC, so without it Due dates would become Overdue and Chores would move to the History at the wrong time.

2. Start it. It restarts on its own after a reboot or a crash:

   ```sh
   docker compose up -d
   docker compose ps            # shows "healthy" once it's answering
   ```

   To build the image on the home machine from the sources instead of pulling it, run `docker compose up -d --build`. This works on a Raspberry Pi; it just takes a while, mostly for the Flutter web build.

3. To update, first [back up](#6-backups) the data, then pull the newest image and restart with it. The data is kept:

   ```sh
   docker compose pull
   docker compose up -d
   ```

   Nothing updates on its own: the server only changes when you run these.

The Household's data lives in the Docker volume `choreban-data`, as `choreban.db`. To see logs, run `docker compose logs -f`. Steps 4–5 below are the same with Docker. For backups, see [step 6](#6-backups).

## 4. Reach it on the home network

Members' phones and computers on the home Wi-Fi reach the server at `http://<home machine's address>:8080`, for example `http://192.168.1.20:8080` or `http://raspberrypi.local:8080`. Give the machine a fixed address (a DHCP reservation on the router) so this doesn't change. Set this address in the app, or open it in a browser for the web app. To install the iPhone app, see [ios-testflight.md](./ios-testflight.md). To install the Android app, see [android.md](./android.md).

## 5. Reach it from outside home with Tailscale

[Tailscale](https://tailscale.com) makes a private network (a "tailnet") between your own devices. Devices in the tailnet can reach the server from anywhere, and nobody else can. Tailscale never sees the Household's data ([ADR 0002](./adr/0002-no-sign-in-trusted-network.md)).

> **Warning: never expose Choreban to the public internet.** Choreban has no sign-in: anyone who can reach it can read, change and delete every Chore and Member. Do **not** forward a port to it on your router, do **not** put it behind a public reverse proxy or tunnel, and do **not** use `tailscale funnel` for it. Only `tailscale serve` (tailnet-only) or the plain tailnet address, as below.

1. Create a Tailscale account and install Tailscale on the home machine, then sign in:
   ```sh
   curl -fsSL https://tailscale.com/install.sh | sh   # Linux; on macOS install the app
   sudo tailscale up
   ```
2. Install Tailscale on each Member's phone or computer and sign them in to the same tailnet (invite them from the Tailscale admin console, or share the home machine with them).
3. Reach the server by the machine's tailnet name, either directly:
   `http://<machine-name>:8080` (MagicDNS), or `http://100.x.y.z:8080`,
   or over HTTPS inside the tailnet with `tailscale serve`:
   ```sh
   sudo tailscale serve --bg 8080
   tailscale serve status        # shows https://<machine-name>.<tailnet>.ts.net
   ```
   `tailscale serve` is only reachable from devices in your tailnet. Check with `tailscale serve status` that nothing says "Funnel on".

On the home network the app keeps working without Tailscale, through the home address from step 4.

## 6. Backups

**The person running the server is responsible for backups.** Choreban does not make any. All the Household's data is in the one SQLite file set by `CHOREBAN_DB` (`/var/lib/choreban/choreban.db` above). A backup is a copy of that file.

The safest way is to stop the server, copy the file, and start it again:

```sh
sudo systemctl stop choreban
sudo cp /var/lib/choreban/choreban.db /somewhere/safe/choreban-$(date +%F).db
sudo systemctl start choreban
```

While the server is running, SQLite also keeps `choreban.db-wal` and `choreban.db-shm` next to the file. If you copy without stopping the server, copy those as well, or use `sqlite3 /var/lib/choreban/choreban.db ".backup '/somewhere/safe/choreban.db'"`. To restore, stop the server, put the copy back at `CHOREBAN_DB`, and start it again.

With Docker Compose, the file is in the `choreban-data` volume. Stop the server, copy the file out with a throwaway container, and start it again:

```sh
docker compose stop
docker run --rm -v choreban_choreban-data:/data -v "$PWD":/backup alpine \
  cp /data/choreban.db /backup/choreban-$(date +%F).db
docker compose start
```

The volume's full name starts with the Compose project name, which is the folder name (`choreban` above). `docker volume ls` shows it. To restore, stop the server and copy the other way, then make the file owned by the container's user: add `&& chown 10001 /data/choreban.db` after the `cp`.
