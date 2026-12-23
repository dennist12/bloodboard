# Bloodboard — Setup & Run (Windows 11 + WSL2)

Bloodboard is a kanban web app written in [Blood](https://github.com/anomalyco/blood).
The server is a native Linux binary running inside WSL2; Windows 11 talks to it through
WSL's localhost forwarding. A user systemd unit starts it with WSL and shuts WSL down
when Bloodboard stops.

```
Windows 11 browser ──► http://localhost:8787
                              │ (WSL2 localhost forwarding)
                              ▼
WSL2 Ubuntu-26.04 ──► bloodboard.service (systemd --user)
                              │
                              ├── /home/den/bloodboard/bloodboard  (native binary)
                              └── /home/den/bloodboard/board.db     (SQLite)
```

## 1. Install WSL2 + Ubuntu

From an elevated PowerShell (once):

```powershell
wsl --install -d Ubuntu-26.04
wsl --set-default Ubuntu-26.04
```

Verify:

```powershell
wsl -l -v        # Ubuntu-26.04 should be Version 2
```

## 2. Install a Blood toolchain inside WSL

Open Ubuntu (or run `wsl` from Windows) and install Blood 0.0.19:

```bash
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version     # blood 0.0.19
echo 'export PATH="$HOME/.blood/bin:$PATH"' >> ~/.bashrc
```

Blood build/test needs Clang 16+.

**Normal machine (recommended, with sudo):**

```bash
sudo apt-get update
sudo apt-get install -y clang lld libc6-dev
export BLOOD_CC=clang
```

**This machine (no passwordless sudo):** Clang 21, LLD and the glibc headers are unpacked
into a user-local sysroot and wrapped by `~/ccbin/clang` (it adds `--sysroot`,
`-isystem` and `-fuse-ld=ld.lld`). Use it via:

```bash
export BLOOD_CC="$HOME/ccbin/clang"
export PATH="$HOME/sysroot/usr/lib/llvm-21/bin:$PATH"   # for wasm-ld / lld if needed
```

The wrapper is already installed at `~/ccbin/clang`; the sysroot is `~/sysroot`
(`~/sysroot/usr/lib/llvm-21/bin/clang`, `~/sysroot/usr/include`, `~/sysroot/usr/lib/x86_64-linux-gnu`).
Keep this in mind on a fresh WSL install: either use `apt` or recreate the sysroot with
`apt-get download` + `dpkg-deb -x` (the packages used: `clang-21 lld-21 libclang-cpp21
libclang-common-21-dev libllvm21 libc6-dev linux-libc-dev libgcc-15-dev libc-dev-bin
rpcsvc-proto libstdc++-15-dev libgcc-15-dev libasan8 libtsan2 libubsan1 libitm1 libgomp1
libquadmath0 libclang-rt-21-dev`).

## 3. Put the project in WSL and build

The source of truth in Windows is this folder
(`...\bloodboard\`). Copy it into the WSL home directory (the unit expects
`/home/den/bloodboard`):

```bash
mkdir -p ~/bloodboard
cp /mnt/c/Users/den/.t3/scratch/2026-12-23-what-web-app-can-you-ead0ec5c/bloodboard/*.blood \
   /mnt/c/Users/den/.t3/scratch/2026-12-23-what-web-app-can-you-ead0ec5c/bloodboard/package.lock \
   ~/bloodboard/
cd ~/bloodboard

export PATH="$HOME/.blood/bin:$PATH"
export BLOOD_CC="$HOME/ccbin/clang"

blood pkg lock          # fetch http, sql, sql.sqlite (needs network once)
blood check
blood test              # 3 tests, sql.sqlite.Memory + HTTP wire bytes
blood build             # -> ~/bloodboard/bloodboard
```

First run creates `~/bloodboard/board.db` with four example cards (only if empty).

## 4. Auto-start with WSL + stop WSL when Bloodboard stops

Create the user systemd unit `~/.config/systemd/user/bloodboard.service`:

```ini
[Unit]
Description=Bloodboard kanban web app
After=network.target

[Service]
Type=simple
WorkingDirectory=/home/den/bloodboard
Environment=PORT=8787
Environment=BOARD_DB=/home/den/bloodboard/board.db
ExecStart=/home/den/bloodboard/bloodboard
ExecStopPost=-/mnt/c/Windows/System32/wsl.exe --shutdown
Restart=no
TimeoutStopSec=5
StandardOutput=append:/home/den/bloodboard/server.log
StandardError=append:/home/den/bloodboard/server.log

[Install]
WantedBy=default.target
```

Enable it (WSL has systemd enabled and lingering is already on for the `den` user):

```bash
loginctl enable-linger "$USER"   # once; keeps the user manager running at boot
systemctl --user daemon-reload
systemctl --user enable --now bloodboard.service
systemctl --user is-active bloodboard.service   # active
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8787/   # 200
```

What this gives you:

- **Starting WSL starts Bloodboard automatically** (unit is in `default.target.wants`).
- **When Bloodboard stops — clean stop, crash, or `pkill -x bloodboard` — `ExecStopPost`
  runs `wsl.exe --shutdown`, so WSL and the WSL VM stop too.**
- `Restart=no` on purpose: it must stay stopped when it stops. Because `ExecStopPost`
  also runs on `systemctl --user restart`, do **not** use `restart`; see "Rebuild" below.

## 5. Run it from Windows

Two launchers live in this folder:

| File | What it does |
|---|---|
| `start-bloodboard.cmd` | Runs WSL (which boots systemd and starts `bloodboard.service`), waits for `http://127.0.0.1:8787/`, opens the browser. `--no-open` skips the browser. |
| `stop-bloodboard.cmd` | Kills `bloodboard` and runs `wsl --shutdown`. |

Double-click `start-bloodboard.cmd`, or from a terminal:

```bat
cd C:\Users\den\.t3\scratch\2026-12-23-what-web-app-can-you-ead0ec5c\bloodboard
start-bloodboard.cmd
```

Open **http://localhost:8787** in any Windows browser.

`start-in-wsl.sh` is the Linux helper the launcher calls: it waits for the service
(starting the unit if needed) and prints the tail of `server.log` on failure.

### Useful commands

```powershell
# Windows
wsl -l -v                              # is WSL running/stopped?
curl.exe http://localhost:8787/api/cards
bloodboard\stop-bloodboard.cmd
```

```bash
# inside WSL
systemctl --user status bloodboard.service
systemctl --user is-active bloodboard.service
curl -s http://127.0.0.1:8787/api/cards
tail -n 30 ~/bloodboard/server.log
```

## 6. Configuration

| Env var | Default | Meaning |
|---|---|---|
| `PORT` | `8787` | TCP port to listen on |
| `BOARD_DB` | `board.db` (relative to working dir) | SQLite database path; the unit sets `/home/den/bloodboard/board.db` |
| `HOST` | all interfaces (`0.0.0.0`) | set `HOST=127.0.0.1` to bind loopback only |

Set them in the unit's `Environment=` lines (`systemctl --user daemon-reload` afterwards)
or on the command line for manual runs:

```bash
PORT=8788 BOARD_DB=/tmp/board-test.db ./bloodboard
```

If you change `PORT`, also update the URL in `start-bloodboard.cmd` and
`start-in-wsl.sh`.

## 7. Editing and rebuilding

1. Edit the source in this Windows folder (e.g. `main.blood`, `bloodboard_tests.blood`).
2. Copy to WSL and build:

   ```bash
   cd ~/bloodboard
   cp /mnt/c/Users/den/.t3/scratch/2026-12-23-what-web-app-can-you-ead0ec5c/bloodboard/main.blood .
   cp /mnt/c/Users/den/.t3/scratch/2026-12-23-what-web-app-can-you-ead0ec5c/bloodboard/bloodboard_tests.blood .
   export PATH="$HOME/.blood/bin:$PATH" BLOOD_CC="$HOME/ccbin/clang"
   blood test && blood lint main.blood bloodboard_tests.blood && blood build
   ```

3. Apply the new binary by cycling WSL (a plain `systemctl --user restart` stops WSL,
   see step 4):

   ```powershell
   bloodboard\stop-bloodboard.cmd
   bloodboard\start-bloodboard.cmd
   ```

The SQLite file `~/bloodboard/board.db` persists across rebuilds and restarts. Delete it
while Bloodboard is stopped to get a fresh board with the four seed cards on next start.

## 8. Free cloud deploy (optional, not set up yet)

The server is already container-friendly (`PORT`, `BOARD_DB`, binds `0.0.0.0`):

- **Vercel / Netlify / GitHub Pages** cannot run this native Blood server directly — only
  static files. The `pkg/ui/web` build (`..\ui-web-preview\`) is static and can be hosted
  there as-is.
- **Vercel-like free containers for Bloodboard:** Render (free Docker web service),
  Koyeb, Hugging Face Spaces (Docker), or Cloud Run free tier. They need a `Dockerfile`
  (base `ubuntu:24.04` is enough — the binary only needs glibc + libm) and a GitHub repo.
  Free tiers usually have **ephemeral disks**, so `board.db` resets on redeploy/spin-down
  (the app reseeds when empty); attach a volume or external DB for persistence.
- Build for unknown cloud CPUs with `BLOOD_CPU=generic blood build --release -o dist/bloodboard`.

## 9. Troubleshooting

| Symptom | Fix |
|---|---|
| `blood: command not found` | `export PATH="$HOME/.blood/bin:$PATH"` |
| build error: `clang` missing / comptime compiler not found | `export BLOOD_CC="$HOME/ccbin/clang"` (this machine) or install `clang lld libc6-dev` |
| `start-bloodboard.cmd` says Bloodboard did not start | `tail -n 30 ~/bloodboard/server.log`; check `systemctl --user status bloodboard.service` |
| Port 8787 already in use | change `PORT` in the unit, or find what holds it: `ss -ltnp \| grep 8787` |
| Board is empty | it was cleared in the UI; restart with a fresh `board.db`, or add cards (examples only seed on an empty DB at startup) |
| WSL is running with nothing else to do | it auto-stops when Bloodboard stops; otherwise `wsl --shutdown` |
| Runs in WSL but `localhost:8787` fails in Windows | make sure it binds `0.0.0.0` (`HOST` not `127.0.0.1`), and check `curl http://127.0.0.1:8787/` from WSL |

## 10. File map

| Location | Contents |
|---|---|
| `<this folder>\main.blood` | app source: schema, SQL, HTML, routes, `BoardApp`, `main` |
| `<this folder>\bloodboard_tests.blood` | 3 offline tests |
| `<this folder>\package.blood`, `package.lock` | deps + pinned hashes (`http`, `sql`, `sql.sqlite`) |
| `<this folder>\start-bloodboard.cmd`, `stop-bloodboard.cmd` | Windows launchers |
| `<this folder>\start-in-wsl.sh` | WSL-side start/wait helper |
| `~/bloodboard/` (WSL) | working copy, built `bloodboard` binary, `board.db`, `server.log` |
| `~/.config/systemd/user/bloodboard.service` | auto-start + stop-WSL unit |
| `~/sysroot`, `~/ccbin/clang` (WSL) | local Clang 21 + glibc headers wrapper |
| `..\ui-web-preview\` | static `pkg/ui/web` demo build |
