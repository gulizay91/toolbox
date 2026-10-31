#!/bin/bash
# PostToolUse hook feeding the status line's git segment.
#
# Claude Code's statusLine JSON only ever describes the session's *current*
# directory, so a session launched from a home directory shows no branch even
# while work happens inside a repo. This hook records the git top-level of
# whatever file the last tool touched into a per-session cache file, which
# statusline-command.sh reads as a fallback. Result: line 1 follows the repo
# being worked on, across any number of repos, with no /add-dir needed.
#
# Deliberately parses the JSON with grep/sed rather than powershell.exe
# ConvertFrom-Json: this runs after *every* matching tool call, and spawning
# PowerShell each time would add noticeable latency. The fields needed are
# simple flat strings, so a regex is sufficient here.
#
# Always exits 0 and prints nothing — a status-line convenience must never
# interfere with the tool call that triggered it.

input=$(cat)

# Pull the first match only. PostToolUse input carries tool_input before
# tool_response, so the first "file_path" is the one the tool was asked for
# rather than anything echoed back in the response.
json_str() {
  printf '%s' "$input" \
    | grep -oE "\"$1\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" \
    | head -1 \
    | sed -E "s/^\"$1\"[[:space:]]*:[[:space:]]*\"(.*)\"$/\1/"
}

session_id=$(json_str session_id)
[ -n "$session_id" ] || exit 0

# Guard against a malformed session_id being used to build a path
case "$session_id" in
  *[!a-zA-Z0-9._-]*|"") exit 0 ;;
esac

# Read/Edit/Write/NotebookEdit use file_path; Glob/Grep use an optional path
target=$(json_str file_path)
[ -n "$target" ] || target=$(json_str path)
[ -n "$target" ] || exit 0

# Undo JSON escaping of Windows separators, then normalize to forward slashes
# so dirname works on paths like C:\Bitbucket\repo\file.yaml
target=${target//\\\\/\\}
target=${target//\\//}

# Resolve relative paths against the tool call's own working directory
case "$target" in
  /*|[A-Za-z]:/*) ;;
  *)
    hook_cwd=$(json_str cwd)
    hook_cwd=${hook_cwd//\\\\/\\}
    hook_cwd=${hook_cwd//\\//}
    [ -n "$hook_cwd" ] && target="$hook_cwd/$target"
    ;;
esac

# The path may be a file or a directory, and for Write it may not exist yet —
# walk up to the nearest directory that does
dir=$target
while [ -n "$dir" ] && [ ! -d "$dir" ]; do
  parent=${dir%/*}
  [ "$parent" = "$dir" ] && break
  dir=$parent
done
[ -d "$dir" ] || exit 0

top=$(git -C "$dir" --no-optional-locks rev-parse --show-toplevel 2>/dev/null)
[ -n "$top" ] || exit 0

cache_dir="${HOME:-$USERPROFILE}/.claude/cache"
cache_file="$cache_dir/statusline-repo-$session_id"

if [ ! -f "$cache_file" ]; then
  # First write for this session: also sweep cache files left by sessions that
  # ended long ago. Doing it only here keeps the cost off the common path.
  mkdir -p "$cache_dir" 2>/dev/null
  find "$cache_dir" -maxdepth 1 -name 'statusline-repo-*' -mtime +14 -delete 2>/dev/null
fi

printf '%s' "$top" > "$cache_file" 2>/dev/null
exit 0
