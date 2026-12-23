# Bloodboard

A tiny kanban board written in [Blood](https://github.com/anomalyco/blood) — server-rendered HTML, a typed SQLite layer, and a small inline vanilla-JS helper. No npm, no client framework, no build step beyond `blood build`.

## Features

- Three columns: **Backlog**, **In Progress**, **Done**
- Add a card with a title, optional details, and Low / Medium / High priority
- Move cards left/right and delete them
- **Clear done** removes everything in Done
- Cards persist in `board.db` (SQLite via `sql` + `sql.sqlite` / `bsqlite`)
- Four example cards are seeded the first time the board is empty
- `GET /api/cards` returns the board as JSON
- All user text is HTML-escaped by `http.HtmlBuf.text`

## Routes

| Method | Path | Purpose |
|---|---|---|
| GET | `/` | Full page (board HTML + inline JS + CSS) |
| GET | `/board` | Board HTML fragment |
| GET | `/api/cards` | JSON array of cards |
| POST | `/cards` | Create a card (`title`, `note`, `priority`, `col`) |
| POST | `/cards/{id}/move` | Move one column left/right (`dir=-1\|1`, clamped to 0..2) |
| POST | `/cards/{id}/delete` | Delete a card |
| POST | `/clear-done` | Delete every card in Done |

## Run it

**Windows 11:** double-click `start-bloodboard.cmd` (starts WSL + Bloodboard, opens
http://localhost:8787); `stop-bloodboard.cmd` stops Bloodboard and shuts WSL down.
Bloodboard auto-starts with WSL via the user systemd unit. Full step-by-step setup,
auto-start, configuration, rebuild and troubleshooting: **[SETUP.md](SETUP.md)**.

Manual (Linux / WSL): needs Blood 0.0.19 and Clang 16+ (`$BLOOD_CC` may point at a clang wrapper).

```sh
# install Blood once (Linux x86-64 / macOS arm64):
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh
export PATH="$HOME/.blood/bin:$PATH"

cd bloodboard
blood test          # 3 offline tests over sql.sqlite.Memory + HTTP wire bytes
blood lint main.blood bloodboard_tests.blood
blood build         # -> ./bloodboard
./bloodboard        # serves http://127.0.0.1:8787
```

Or `blood run` to build and start in one step. `board.db` is created in the current
directory, so run from wherever you want the database stored. Environment variables:
`PORT` (default `8787`), `BOARD_DB` (default `board.db`), `HOST` (`127.0.0.1` for loopback
only; defaults to all interfaces).

## Layout

- `main.blood` — schema, queries, HTML renderer, routes, `BoardApp` HTTP layer, `main`
- `bloodboard_tests.blood` — helper clamping, seeding, and an end-to-end HTTP test
  (create → escape check → JSON API → move → clear done → 404)
- `package.blood` — deps: `sql`, `sql.sqlite`, `http` with capability grants
- `package.lock` — pinned package hashes
- `SETUP.md` — Windows 11 + WSL2 setup, auto-start unit, run/stop/rebuild guide
- `start-bloodboard.cmd`, `stop-bloodboard.cmd`, `start-in-wsl.sh` — Windows launchers
