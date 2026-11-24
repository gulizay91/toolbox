# machine-setup

Bootstraps a Windows dev machine after a reimage.

## Default (`default-setup.ps1` / `make setup`)

The baseline every developer needs:

- Git
- .NET 8 SDK
- .NET 10 SDK
- Docker Desktop
- Python 3.13

## Optional (run individually, not part of the default)

Not every developer needs these. Run only the ones you want, via `make <target>` or the script directly.

| What | Script | Make target |
|---|---|---|
| WSL2 + Ubuntu, prompts for username/password | `scripts/wsl-ubuntu.ps1` | `make wsl` |
| zsh + Oh My Zsh + Powerlevel10k, inside WSL | `scripts/oh-my-zsh.ps1` | `make zsh` |
| RabbitMQ + Erlang, pinned versions (see below), `rabbitmq`/`rabbitmq` admin user | `scripts/rabbitmq.ps1` | `make rabbitmq` |
| Git global config (`user.name`, `user.email`, ...) | `scripts/git-config.ps1` | `make git-config` |
| NuGet sources, from `config/nuget-sources.psd1` | `scripts/nuget-sources.ps1` | `make nuget` |
| Elasticsearch + Kibana, via `docker/elastic-kibana-local.yml` | `scripts/docker-elastic-kibana.ps1` | `make docker-elastic-kibana` |
| MariaDB, via `docker/mariadb-local.yml` | `scripts/docker-mariadb.ps1` | `make docker-mariadb` |
| Consul, native CLI + desktop shortcut, see below | `scripts/consul.ps1` | `make consul` |
| Consul, in Docker instead, via `docker/consul-local.yml` | `scripts/docker-consul.ps1` | `make docker-consul` |
| Redis, via `docker/redis-local.yml`, no password, on `localhost:6379` | `scripts/docker-redis.ps1` | `make docker-redis` |
| EventStore `24.10.9`, via `docker/eventstore-local.yml`, insecure (no login), UI on http://localhost:2113 | `scripts/docker-eventstore.ps1` | `make docker-eventstore` |
| Oh My Posh, for native PowerShell prompts | `scripts/oh-my-posh.ps1` | `make oh-my-posh` |
| RedisInsight | `scripts/redisinsight.ps1` | `make redisinsight` |
| Claude Code status line, see below | `scripts/claude-statusline.ps1` | `make claude-statusline` |
| Live CPU, RAM, disk and network in the PowerShell tab title, see below | `scripts/terminal-stats.ps1` | `make terminal-stats` |
| Desktop shortcut that nudges the mouse every minute so the screen doesn't lock, see below | `scripts/keep-awake.ps1` | `make keep-awake` |

### Stopping the Docker stacks

```bash
make docker-elastic-kibana-stop   # stop, keep the containers
make docker-mariadb-stop
make docker-consul-stop
make docker-redis-stop
make docker-eventstore-stop

make docker-elastic-kibana-down   # remove the containers (Elasticsearch's data survives, it's on the esdata1 volume)
make docker-mariadb-down
make docker-consul-down
make docker-redis-down            # Redis keeps its data, it's on the redis-local-data volume
make docker-eventstore-down       # EventStore keeps its data, it's on the eventstore-local-data volume
```

## Usage

Open a terminal **as Administrator**. Winget, WSL, RabbitMQ's service, and Docker Desktop's install all need elevation.

On a fresh machine, install WSL first. Docker Desktop runs on the WSL2 backend and won't start without it. Check with `wsl --status`. If it says WSL isn't installed, run one of these, then reboot:

```powershell
wsl --install --no-distribution  # WSL only, enough for Docker
.\machine-setup\scripts\wsl-ubuntu.ps1  # or WSL + Ubuntu, if you also want a Linux shell
```

Then run the setup:

```powershell
cd machine-setup
.\default-setup.ps1              # the default 5 packages
.\scripts\rabbitmq.ps1           # or any one optional step directly
```

or, via `make` (still needs to run from an elevated shell):

```bash
cd machine-setup
make setup
make rabbitmq
make docker-elastic-kibana
```

Every step checks whether it's already done and skips itself if so. Safe to re-run any script or `make` target any time, it only installs what's still missing and never re-installs or downgrades something that's already there.

If the WSL user doesn't exist yet, `scripts/wsl-ubuntu.ps1` prompts for a username and password interactively (`-WslUsername`/`-WslPassword` can be passed instead to skip the prompt). If you already have an Ubuntu WSL distro with a different default user, this adds the new user alongside it and makes it the new default. Your existing user is untouched.

## RabbitMQ / Erlang version pin

`scripts/rabbitmq.ps1` pins Erlang to `27.3.4.13` and RabbitMQ to `4.3.4`. These are not "latest", they're versions confirmed compatible with each other. Check https://www.rabbitmq.com/docs/which-erlang before changing either one. RabbitMQ has real compatibility restrictions on the Erlang major version, a newer Erlang can silently break RabbitMQ and is painful to downgrade from.

## Consul

Two independent options, pick one:

- `scripts/consul.ps1`: installs the Consul CLI via winget, adds a `Consul.lnk` desktop shortcut running `consul agent -dev -client=0.0.0.0 -ui`. Double-click to start, close the window to stop. Dev mode keeps everything in memory, closing it wipes all data.
- `scripts/docker-consul.ps1`: runs Consul in Docker instead (`docker/consul-local.yml`), `restart: unless-stopped`, so it stays up in the background without needing the window open.

Both expose the UI at http://localhost:8500.

## Before running the NuGet step

Add entries to `config/nuget-sources.psd1` if you need additional feeds.

## Claude Code status line

`claude-statusline/` holds a two-line status line for Claude Code (model, dir, repo, branch, context and usage bars), see `claude-statusline/README.md` for what it shows.

`scripts/claude-statusline.ps1` copies both `.sh` files into `%USERPROFILE%\.claude\` with LF endings, then adds the `statusLine` and `PostToolUse` hook entries to `settings.json`. Existing `PostToolUse` hooks are kept. A different `statusLine` is replaced. The previous file is saved as `settings.json.bak`. Restart Claude Code afterwards.

## Terminal stats

`terminal-stats/terminal-stats.ps1` shows live machine usage in the PowerShell tab title, refreshed every 2 seconds:

```
CPU 45/6% RAM 58% DSK 3% ↓1.2 ↑0.3 Mb
```

- `CPU 45/6%`: the first number is the value Task Manager shows (`% Processor Utility`). It also counts how fast the CPU is clocked compared to its base speed, so on laptops with a low base clock it can read far higher than the actual load, up to 100% while little is running.
- The second number is the share of time the CPU cores were actually busy (`% Processor Time`). When the first is high but the second is low, nothing is overloading the machine.
- `RAM` is memory in use, `DSK` is disk active time, `↓ ↑` is download/upload in Mbit/s on the busiest network adapter.

Windows Terminal cuts long tab titles short. To see the whole line, set Settings > Appearance > Tab width mode to "Title length" (`"tabWidthMode": "titleLength"` in `settings.json`).

`scripts/terminal-stats.ps1` copies the script to `%USERPROFILE%\.terminal-stats\` and adds one line to your PowerShell profile that loads it. Open a new PowerShell tab afterwards. To try it in the current tab only, without installing, dot-source it: `. .\terminal-stats\terminal-stats.ps1`.

- Only interactive console sessions start it, scripts and `-Command` runs are skipped.
- RAM shows as soon as the prompt appears, the other values follow about 2 seconds later.
- While a command runs, a program that sets its own tab title (Claude Code, for example) keeps it, the stats come back at the next prompt.
- The window title an Oh My Posh theme sets is dropped, so it doesn't overwrite the stats at every prompt.
- It reads Windows performance counters, about 0.01% CPU and 10-25 MB RAM per open tab.
- Counter names are English, so it needs an English Windows display language.
- To remove it, delete the `terminal-stats` line from your profile (`notepad $PROFILE`).

## Keep awake

`scripts/keep-awake.ps1` adds a `kp.lnk` desktop shortcut that runs `keep-awake/keep-awake-loop.ps1`. The loop moves the mouse 25 pixels right and back every 60 seconds, so the screen doesn't lock. Double-click to start, close the window to stop.

- It doesn't start by itself after a reboot, double-click the shortcut again.
- The shortcut points at the script inside this repo. If you move the repo, delete `kp.lnk` and re-run the script.
- To remove it, delete `kp.lnk` from the desktop. Nothing else is installed.

## Things that need a manual follow-up

- **First-ever WSL install** on a machine usually needs one reboot before the Ubuntu user can be created. If the WSL step errors out, reboot and re-run it, already-completed parts are skipped automatically.
- **Powerlevel10k** runs its `p10k configure` wizard the first time you open a zsh terminal in WSL, that part is interactive by design.
- **Oh My Posh** needs your terminal's font set to `MesloLGM Nerd Font Mono` to render correctly, that's a terminal setting, not something the script can set.
- **Docker Desktop** needs WSL installed first, see [Usage](#usage). Without it, its first launch stops at a "Windows Subsystem for Linux must be updated" prompt.

## Layout

```
machine-setup/
  default-setup.ps1              # default: Git, .NET 8 + 10 SDKs, Docker Desktop, Python
  Makefile
  scripts/
    common.ps1                   # shared helper functions
    default-tools.ps1            # called by default-setup.ps1
    wsl-ubuntu.ps1                # optional
    oh-my-zsh.ps1                 # optional
    rabbitmq.ps1                  # optional
    git-config.ps1                # optional
    nuget-sources.ps1             # optional
    docker-elastic-kibana.ps1     # optional
    docker-mariadb.ps1            # optional
    consul.ps1                    # optional
    docker-consul.ps1             # optional
    docker-redis.ps1              # optional
    docker-eventstore.ps1         # optional
    oh-my-posh.ps1                # optional
    redisinsight.ps1              # optional
    claude-statusline.ps1         # optional
    terminal-stats.ps1            # optional
    keep-awake.ps1                # optional
  config/
    nuget-sources.psd1          # edit this with your feed(s)
  docker/
    elastic-kibana-local.yml    # Elasticsearch + Kibana
    mariadb-local.yml           # MariaDB
    consul-local.yml            # Consul
    redis-local.yml             # Redis
    eventstore-local.yml        # EventStore
  claude-statusline/
    statusline-command.sh       # Claude Code status line
    hooks/
      statusline-track-repo.sh  # optional PostToolUse hook
    settings-snippet.json       # merge into ~/.claude/settings.json
    README.md                   # install steps
  terminal-stats/
    terminal-stats.ps1          # live usage in the PowerShell tab title
  keep-awake/
    keep-awake-loop.ps1         # nudges the mouse every minute
```
