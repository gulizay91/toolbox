# macos-machine-setup

Bootstraps a macOS dev machine. The macOS counterpart of `windows-machine-setup`, so far with fewer steps.

## Optional (run individually)

Run only the ones you want, via `make <target>` or the script directly.

| What | Script | Make target |
|---|---|---|
| Oh My Zsh + Powerlevel10k | `scripts/oh-my-zsh.sh` | `make zsh` |
| Claude Code status line, see below | `scripts/claude-statusline.sh` | `make claude-statusline` |

## Usage

No `sudo` needed. Run from a normal terminal:

```bash
cd macos-machine-setup
make zsh
make claude-statusline
```

or call a script directly:

```bash
bash scripts/claude-statusline.sh
```

Every step checks whether it's already done and skips itself if so. Safe to re-run any script or `make` target any time.

## Claude Code status line

`claude-statusline/` holds a two-line status line for Claude Code (model, dir, repo, branch, context and usage bars), see `claude-statusline/README.md` for what it shows.

`scripts/claude-statusline.sh` installs `jq` through Homebrew if it's missing, copies both `.sh` files into `~/.claude/`, then adds the `statusLine` and `PostToolUse` hook entries to `~/.claude/settings.json`. Existing `PostToolUse` hooks are kept. A different `statusLine` is replaced. The previous file is saved as `settings.json.bak`. Restart Claude Code afterwards.

## Things that need a manual follow-up

- **Xcode Command Line Tools** must be installed before `make zsh` (`xcode-select --install`), that is where `git` comes from.
- **Powerlevel10k** runs its `p10k configure` wizard the first time you open a zsh terminal, that part is interactive by design. It can install the Meslo Nerd Font for iTerm2. In Terminal.app the font has to be set by hand.

## Layout

```
macos-machine-setup/
  Makefile
  scripts/
    common.sh                   # shared output helpers
    oh-my-zsh.sh                # optional
    claude-statusline.sh        # optional
  claude-statusline/
    statusline-command.sh       # Claude Code status line
    hooks/
      statusline-track-repo.sh  # optional PostToolUse hook
    settings-snippet.json       # what the script merges into ~/.claude/settings.json
    README.md                   # what the status line shows, manual install steps
```