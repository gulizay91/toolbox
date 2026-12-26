# Claude Code status line (macOS)

A two-line status line for Claude Code:

```
Opus 5.5 | ~/Bitbucket/some-repo | owner/some-repo | Branch feature/SPORTX-1234
Context ███░░░░░ 38% | Session █░░░░░░░ 12% ⏱  3h41m | Weekly ██▍░░░░░ 30% ⏱  tomorrow 09:00 | Effort high | Think OFF | Tokens 15.5k | 12m 34s
```

**Line 1:** model, current directory, repo (`owner/name` from the origin remote) and branch.

- `↪` before the repo means the git info comes from the repo you're working in, not the current directory. This happens when Claude was started outside a repo, e.g. in your home directory.
- `local` means the repo has no origin remote. `no repo` means no repo was found.
- A detached HEAD shows as `detached@<sha>` in yellow.

**Line 2:** context window used, 5-hour session usage with time until reset, 7-day usage with the date it resets, effort level, thinking on/off, session tokens and session duration.

- The bars turn green, then yellow above 60%, then red above 85%.
- The unfilled part of a bar is a solid, darker shade of the bar's color. The sample above has no color, so it shows that part as `░`.
- `~` before a usage percentage means the value was carried over from an earlier session. It is replaced once the first response comes in.
- Markers appear for fast mode (⚡), extended thinking (🧠) and a non-default output style (🎨).

## Requirements

- **macOS** with the built-in `bash` (3.2 is fine) and `git`.
- **`jq`**. Install it with `brew install jq` if `jq --version` doesn't work. Recent macOS versions include it at `/usr/bin/jq`. If `jq` is missing, the status line says so instead of showing the two lines.
- The 5h/7d usage bars only show on Claude subscription plans (Pro/Max/Team/Enterprise). Other plans don't receive rate-limit data.

It should also run on Linux: when BSD `date` isn't there, it falls back to GNU `date`.

## Install

1. Copy the files into your Claude config folder:

   ```sh
   mkdir -p ~/.claude/hooks
   cp statusline-command.sh ~/.claude/
   cp hooks/statusline-track-repo.sh ~/.claude/hooks/
   ```

2. Open `~/.claude/settings.json` and merge in the `statusLine` and `hooks` blocks from `settings-snippet.json`. You don't need to edit any paths, because they use `~`.
   - If you already have a `PostToolUse` hook, add this entry to your existing array instead of replacing the array.

3. Restart Claude Code.

### The hook is optional

`statusline-track-repo.sh` only matters if you start Claude outside a repo. It records which repo the last file Claude touched belongs to, so line 1 shows that repo's branch. If you always start Claude inside a repo, you can skip the hook. In that case, without it, a session started outside a repo falls back to the first `/add-dir` directory that is a repo, or shows `no repo`.

## Files it writes

Both go in `~/.claude/cache/`:

- `statusline-limits` holds the last usage reading, so line 2 is filled in before the session's first request.
- `statusline-repo-<session-id>` is written by the hook. Files older than 14 days are deleted automatically.
