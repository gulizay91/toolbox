#!/bin/bash
set -e
. "$(dirname "$0")/common.sh"

source_dir="$(cd "$(dirname "$0")/../claude-statusline" && pwd)"
claude_dir="$HOME/.claude"
settings_path="$claude_dir/settings.json"
status_line_command='bash ~/.claude/statusline-command.sh'
hook_command='bash ~/.claude/hooks/statusline-track-repo.sh'

# The status line parses its input with jq, and this script uses it for settings.json too
if command -v jq >/dev/null 2>&1; then
  write_skip "jq already installed"
elif command -v brew >/dev/null 2>&1; then
  echo "  Installing jq..."
  brew install jq
  write_ok "jq installed"
else
  write_err "jq not found and Homebrew isn't installed, install one of them and re-run this step"
  exit 1
fi

# Strips CR in case the repo was checked out with CRLF endings, bash chokes on them
copy_script() {
  local source=$1 destination=$2
  if [ -f "$destination" ] && tr -d '\r' < "$source" | cmp -s - "$destination"; then
    write_skip "$destination already up to date"
    return
  fi
  mkdir -p "$(dirname "$destination")"
  tr -d '\r' < "$source" > "$destination"
  write_ok "Copied $(basename "$source") to $destination"
}

copy_script "$source_dir/statusline-command.sh" "$claude_dir/statusline-command.sh"
copy_script "$source_dir/hooks/statusline-track-repo.sh" "$claude_dir/hooks/statusline-track-repo.sh"

settings=$(cat "$settings_path" 2>/dev/null || true)
[ -n "$settings" ] || settings='{}'
if ! jq empty <<< "$settings" 2>/dev/null; then
  write_err "$settings_path is not valid JSON, fix it and re-run this step"
  exit 1
fi
updated=$settings

if [ "$(jq -r '.statusLine.command // ""' <<< "$updated")" = "$status_line_command" ]; then
  write_skip "statusLine already set in settings.json"
else
  current=$(jq -r '.statusLine.command // ""' <<< "$updated")
  [ -z "$current" ] || echo "  Replacing existing statusLine: $current"
  updated=$(jq --arg cmd "$status_line_command" '.statusLine = {type: "command", command: $cmd}' <<< "$updated")
  write_ok "statusLine set in settings.json"
fi

if jq -e 'any(.hooks.PostToolUse[]?.hooks[]?; (.command // "") | contains("statusline-track-repo.sh"))' <<< "$updated" >/dev/null; then
  write_skip "PostToolUse hook already set in settings.json"
else
  # Appended, so any PostToolUse hooks already there are kept
  updated=$(jq --arg cmd "$hook_command" '.hooks.PostToolUse += [{matcher: "Read|Edit|Write|NotebookEdit|Glob|Grep", hooks: [{type: "command", command: $cmd, timeout: 10, async: true}]}]' <<< "$updated")
  write_ok "PostToolUse hook added to settings.json"
fi

if [ "$updated" != "$settings" ]; then
  if [ -f "$settings_path" ]; then
    cp "$settings_path" "$settings_path.bak"
    write_ok "Previous settings saved as $settings_path.bak"
  fi
  printf '%s\n' "$updated" > "$settings_path"
fi

write_ok "Claude Code status line installed. Restart Claude Code to see it."