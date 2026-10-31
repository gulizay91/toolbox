# machine-setup

Bootstraps a Windows dev machine after a reimage.

## Default (`default-setup.ps1` / `make setup`)

The baseline every developer needs:

- Git
- .NET 8 SDK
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
| Oh My Posh, for native PowerShell prompts | `scripts/oh-my-posh.ps1` | `make oh-my-posh` |
| RedisInsight | `scripts/redisinsight.ps1` | `make redisinsight` |
| Claude Code status line, see below | `scripts/claude-statusline.ps1` | `make claude-statusline` |

EventStore is intentionally not included yet.

### Stopping the Docker stacks

```bash
make docker-elastic-kibana-stop   # stop, keep the containers
make docker-mariadb-stop
make docker-consul-stop
make docker-redis-stop

make docker-elastic-kibana-down   # remove the containers (Elasticsearch's data survives, it's on the esdata1 volume)
make docker-mariadb-down
make docker-consul-down
make docker-redis-down            # Redis keeps its data, it's on the redis-local-data volume
```

## Usage

Open a terminal **as Administrator**. Winget, WSL, RabbitMQ's service, and Docker Desktop's install all need elevation.

```powershell
cd machine-setup
.\default-setup.ps1              # the default 4 packages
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

`config/nuget-sources.psd1` already has the `GiGBettingCloudNuget` feed configured. Add more entries there if you need additional feeds.

## Claude Code status line

`claude-statusline/` holds a two-line status line for Claude Code (model, dir, repo, branch, context and usage bars), see `claude-statusline/README.md` for what it shows.

`scripts/claude-statusline.ps1` copies both `.sh` files into `%USERPROFILE%\.claude\` with LF endings, then adds the `statusLine` and `PostToolUse` hook entries to `settings.json`. Existing `PostToolUse` hooks are kept. A different `statusLine` is replaced. The previous file is saved as `settings.json.bak`. Restart Claude Code afterwards.

## Things that need a manual follow-up

- **First-ever WSL install** on a machine usually needs one reboot before the Ubuntu user can be created. If the WSL step errors out, reboot and re-run it, already-completed parts are skipped automatically.
- **Powerlevel10k** runs its `p10k configure` wizard the first time you open a zsh terminal in WSL, that part is interactive by design.
- **Oh My Posh** needs your terminal's font set to `MesloLGM Nerd Font Mono` to render correctly, that's a terminal setting, not something the script can set.
- **Docker Desktop** may prompt for a restart or WSL2 backend setup on its very first launch.

## Layout

```
machine-setup/
  default-setup.ps1              # default: Git, .NET SDK, Docker Desktop, Python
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
    oh-my-posh.ps1                # optional
    redisinsight.ps1              # optional
    claude-statusline.ps1         # optional
  config/
    nuget-sources.psd1          # edit this with your feed(s)
  docker/
    elastic-kibana-local.yml    # Elasticsearch + Kibana
    mariadb-local.yml           # MariaDB
    consul-local.yml            # Consul
    redis-local.yml             # Redis
  claude-statusline/
    statusline-command.sh       # Claude Code status line
    hooks/
      statusline-track-repo.sh  # optional PostToolUse hook
    settings-snippet.json       # merge into ~/.claude/settings.json
    README.md                   # install steps
```
