#!/bin/bash
# Claude Code statusLine:
#   line 1: model display name, current directory, git branch/repo info
#   line 2: context window used, 5h session usage, 7d all-models usage
#           (each as a block-character progress bar), reasoning effort level,
#           small markers for fast mode / extended thinking / non-default
#           output style, session token count, and session duration
#
# The 5h window also shows the time left before it resets, and the 7d window the
# date it ends, both marked with a stopwatch icon.
#
# The context and rate-limit figures only exist once a session has made its first
# API request, so both are backfilled at startup (full window / last cached
# reading) to keep line 2 populated from the first frame. A '~' before a usage
# percentage means it was carried over from a previous session, not measured.
#
# Parses the input JSON via powershell.exe (ConvertFrom-Json) instead of jq,
# since jq isn't installed on this machine.
input=$(cat)

# Use a non-whitespace delimiter (unit separator, 0x1F) so empty fields
# (e.g. no repo, or rate_limits absent on non-subscriber plans) don't get
# collapsed by bash's IFS-whitespace field splitting
fields=$(printf '%s' "$input" | powershell.exe -NoProfile -Command '
  $json = [Console]::In.ReadToEnd() | ConvertFrom-Json
  $us = [char]0x1F
  $model = $json.model.display_name
  $dir = $json.workspace.current_dir
  $repo = if ($json.workspace.repo) { $json.workspace.repo.owner + "/" + $json.workspace.repo.name } else { "" }
  $remaining = if ($null -ne $json.context_window.remaining_percentage) { $json.context_window.remaining_percentage } else { "" }
  $duration = if ($null -ne $json.cost.total_duration_ms) { $json.cost.total_duration_ms } else { "" }
  $fiveHour = if ($null -ne $json.rate_limits.five_hour.used_percentage) { $json.rate_limits.five_hour.used_percentage } else { "" }
  $sevenDay = if ($null -ne $json.rate_limits.seven_day.used_percentage) { $json.rate_limits.seven_day.used_percentage } else { "" }
  # Unix epoch seconds at which each usage window rolls over
  $fiveHourReset = if ($null -ne $json.rate_limits.five_hour.resets_at) { $json.rate_limits.five_hour.resets_at } else { "" }
  $sevenDayReset = if ($null -ne $json.rate_limits.seven_day.resets_at) { $json.rate_limits.seven_day.resets_at } else { "" }
  $inputTokens = if ($null -ne $json.context_window.total_input_tokens) { $json.context_window.total_input_tokens } else { "" }
  $outputTokens = if ($null -ne $json.context_window.total_output_tokens) { $json.context_window.total_output_tokens } else { "" }
  $effort = if ($json.effort.level) { $json.effort.level } else { "" }
  $fastMode = if ($json.fast_mode) { "1" } else { "0" }
  $thinking = if ($json.thinking.enabled) { "1" } else { "0" }
  $outputStyle = if ($json.output_style.name) { $json.output_style.name } else { "" }
  # Directories added via /add-dir, joined with a record separator (0x1E) so the
  # whole list travels as a single 0x1F-delimited field
  $rs = [char]0x1E
  $addedDirs = if ($json.workspace.added_dirs) { $json.workspace.added_dirs -join $rs } else { "" }
  $sessionId = if ($json.session_id) { $json.session_id } else { "" }
  # New fields are appended, never inserted, so the read below keeps its positions
  "$model$us$dir$us$repo$us$remaining$us$duration$us$fiveHour$us$sevenDay$us$inputTokens$us$outputTokens$us$effort$us$fastMode$us$thinking$us$outputStyle$us$addedDirs$us$sessionId$us$fiveHourReset$us$sevenDayReset"
')
IFS=$'\x1f' read -r model dir repo remaining duration_ms five_hour_used seven_day_used input_tokens output_tokens effort fast_mode thinking output_style added_dirs session_id five_hour_reset seven_day_reset <<< "$fields"

# Epoch values must be integers for the arithmetic and comparisons below; drop any
# decimal part in case they ever arrive as floats (used_percentage already does)
five_hour_reset=${five_hour_reset%%.*}
seven_day_reset=${seven_day_reset%%.*}

# Normalize Windows-style backslashes to forward slashes.
# Derive the home directory from USERPROFILE rather than $HOME: under Git Bash
# $HOME is MSYS-style (/c/Users/...) while current_dir is native Windows
# (C:\Users\...), so comparing against $HOME would never match.
dir_unix=$(echo "$dir" | sed 's#\\#/#g')
home_unix=$(echo "${USERPROFILE:-$HOME}" | sed 's#\\#/#g')

# Collapse the home directory prefix to ~
case "$dir_unix" in
  "$home_unix"/*) dir_display="~${dir_unix#$home_unix}" ;;
  "$home_unix") dir_display="~" ;;
  *) dir_display="$dir_unix" ;;
esac

# Pick the directory the git segment describes. Normally that's the current
# directory, but when Claude Code was launched somewhere that isn't a repo (a
# home directory, say) fall back, in order, to:
#   1. the repo of the file Claude last touched, recorded by the
#      hooks/statusline-track-repo.sh PostToolUse hook — this is what lets one
#      home-dir session follow work across any number of repos
#   2. the first /add-dir directory that is a repo
# --no-optional-locks so we never block on a git operation that's in progress.
is_repo() { git -C "$1" --no-optional-locks rev-parse --is-inside-work-tree >/dev/null 2>&1; }

git_dir=""
from_elsewhere=""
if is_repo "$dir"; then
  git_dir="$dir"
else
  cache_file="${HOME:-$USERPROFILE}/.claude/cache/statusline-repo-$session_id"
  if [ -n "$session_id" ] && [ -f "$cache_file" ]; then
    tracked=$(cat "$cache_file" 2>/dev/null)
    # Re-check rather than trusting the cache: the repo may have been moved or
    # deleted since the hook wrote it
    if [ -n "$tracked" ] && is_repo "$tracked"; then
      git_dir="$tracked"
      from_elsewhere=1
    fi
  fi

  if [ -z "$git_dir" ]; then
    IFS=$'\x1e' read -r -a added_dir_list <<< "$added_dirs"
    for d in "${added_dir_list[@]}"; do
      [ -n "$d" ] || continue
      if is_repo "$d"; then
        git_dir="$d"
        from_elsewhere=1
        break
      fi
    done
  fi
fi

branch=""
if [ -n "$git_dir" ]; then
  branch=$(git -C "$git_dir" --no-optional-locks branch --show-current 2>/dev/null)
  if [ -z "$branch" ]; then
    # Detached HEAD: --show-current prints nothing. Name the commit instead — a
    # short SHA says where you actually are, which a placeholder can't.
    # (An unborn branch in a fresh repo is not this case: --show-current does
    # report the branch name there, even with no commits yet.)
    sha=$(git -C "$git_dir" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
    if [ -n "$sha" ]; then
      branch="detached@${sha}"
    else
      # A repo with no resolvable HEAD at all, e.g. a bare repo
      branch="unknown"
    fi
  fi
fi

# workspace.repo is only populated when the *current* directory is a repo, so
# derive owner/name from the origin remote ourselves whenever it's missing but we
# do have a repo — both when we fell back to one elsewhere, and in the rare case
# where the cwd is a repo yet workspace.repo wasn't supplied. Without this second
# case a perfectly ordinary repo would fall through to the "local" default below,
# which should only ever mean "this repo has no origin remote".
if [ -z "$repo" ] && [ -n "$git_dir" ]; then
  origin_url=$(git -C "$git_dir" --no-optional-locks remote get-url origin 2>/dev/null)
  if [ -n "$origin_url" ]; then
    # Strip the .git suffix, any scheme and user@ prefix, then turn a scp-style
    # "host:owner/repo" colon into a slash so the last two path segments are
    # always owner and name
    p=${origin_url%.git}
    p=${p%/}
    p=${p#*://}
    p=${p#*@}
    p=${p//:/\/}
    name=${p##*/}
    rest=${p%/*}
    owner=${rest##*/}
    [ -n "$owner" ] && [ -n "$name" ] && [ "$owner" != "$name" ] && repo="$owner/$name"
  fi
fi

# The repo and the branch are separate segments on line 1: "owner/repo" and a
# labelled "Branch <name>". Either can be missing on its own — a repo with no
# origin remote has a branch but no owner/name, and a detached HEAD has the
# reverse — so each is emitted independently, and each has its own default (see
# the line 1 assembly below) so the line never just trails off after the
# directory.
#
# The arrow prefixes the repo segment when the git info describes somewhere
# other than the current directory, so it isn't misread as cwd. It's applied
# during assembly rather than here, so that it also reaches the default value —
# a remote-less repo found via the tracking hook is still elsewhere.
ICON_ELSEWHERE=$(printf '\xe2\x86\xaa') # U+21AA rightwards arrow with hook
ICON_CLOCK=$(printf '\xe2\x8f\xb1')          # U+23F1 stopwatch (single-width)

# Compact countdown to the 5h window's reset: "3h41m", "41m", "<1m"
format_countdown() {
  local secs=$1 h m
  [ "$secs" -le 0 ] && { printf '<1m'; return; }
  h=$((secs / 3600))
  m=$(((secs % 3600) / 60))
  if [ "$h" -gt 0 ]; then
    printf '%dh%02dm' "$h" "$m"
  elif [ "$m" -gt 0 ]; then
    printf '%dm' "$m"
  else
    printf '<1m'
  fi
}

# The 7d window's end, as a date. It frequently lands later the same day, so a
# bare date would read as ambiguous — the time is always carried, with
# today/tomorrow shorthand for the two near cases.
format_reset_date() {
  local ts=$1 parts day hm datemon today tomorrow
  # Every rendering of the timestamp comes from a single date invocation, and the
  # 'tomorrow' lookup is skipped once 'today' matches: process spawns dominate
  # this script's runtime on Windows, so the call count is worth minimising.
  parts=$(date -d "@$ts" '+%Y-%m-%d|%H:%M|%-d %b' 2>/dev/null) || return 1
  [ -n "$parts" ] || return 1
  IFS='|' read -r day hm datemon <<< "$parts"
  today=$(date '+%Y-%m-%d' 2>/dev/null)
  if [ -n "$today" ] && [ "$day" = "$today" ]; then
    printf 'today %s' "$hm"
    return
  fi
  tomorrow=$(date -d 'tomorrow' '+%Y-%m-%d' 2>/dev/null)
  if [ -n "$tomorrow" ] && [ "$day" = "$tomorrow" ]; then
    printf 'tomorrow %s' "$hm"
    return
  fi
  printf '%s %s' "$datemon" "$hm"
}

git_info="$repo"

# Round percentages to whole numbers when present
round_pct() { [ -n "$1" ] && printf '%.0f' "$1" 2>/dev/null; }

# --- Filling the startup gap -------------------------------------------------
# Before a session's first API round-trip there is no response to measure, so the
# input JSON carries neither context_window nor rate_limits, and the three
# progress-bar segments below would drop out entirely — leaving line 2 looking
# empty until the first query. Both figures are recoverable.

# 1. Context: a session that has sent nothing has consumed (almost) nothing, so
#    read an absent figure as a full window rather than dropping the bar. The
#    measured value replaces it as soon as the first response lands.
[ -z "$remaining" ] && remaining=100

# 2. Rate limits: these are account-scoped and outlive any single session, so
#    cache each fresh reading and fall back to the most recent one while the
#    field is absent. Carried-over values are flagged stale and rendered with a
#    '~' prefix (see the Session/Weekly segments) so they are never misread as
#    live measurements.
limits_cache="${HOME:-$USERPROFILE}/.claude/cache/statusline-limits"
five_hour_stale=""
seven_day_stale=""
cached_five=""
cached_five_reset=""
cached_seven=""
cached_seven_reset=""
if [ -f "$limits_cache" ]; then
  # Format: "v2", 5h percentage, 5h resets_at, 7d percentage, 7d resets_at.
  # The version tag matters: a pre-v2 file holds just the two percentages, so
  # reading it positionally would take the old 7d percentage as a 5h reset
  # timestamp — a small number, i.e. 1970, i.e. wrongly "expired". Untagged files
  # are therefore read in the old layout, with the reset times left unknown, and
  # get upgraded on the first fresh reading.
  IFS=$'\x1f' read -r c1 c2 c3 c4 c5 < "$limits_cache"
  if [ "$c1" = "v2" ]; then
    cached_five="$c2"
    cached_five_reset="$c3"
    cached_seven="$c4"
    cached_seven_reset="$c5"
  else
    cached_five="$c1"
    cached_seven="$c2"
  fi
fi

# Guard the comparisons and arithmetic below against anything non-numeric
for v in five_hour_reset seven_day_reset cached_five_reset cached_seven_reset; do
  case "${!v}" in *[!0-9]*) eval "$v=''" ;; esac
done

now_epoch=$(date +%s 2>/dev/null)
case "$now_epoch" in *[!0-9]*) now_epoch="" ;; esac

# A cached window whose resets_at has already passed has rolled over, which makes
# the stored percentage not merely stale but wrong. Usage restarts from zero at
# that point, so 0 is the better estimate; any consumption from another session
# corrects itself on this session's first response.
is_expired() {
  [ -n "$1" ] || return 1
  [ -n "$now_epoch" ] || return 1
  [ "$1" -le "$now_epoch" ] 2>/dev/null
}

if [ -z "$five_hour_used" ] && [ -n "$cached_five" ]; then
  five_hour_stale=1
  if is_expired "$cached_five_reset"; then
    five_hour_used=0
    # The window has rolled and the next reset time is unknown, so there is no
    # countdown to show until a live reading arrives
    five_hour_reset=""
  else
    five_hour_used="$cached_five"
    five_hour_reset="$cached_five_reset"
  fi
fi
if [ -z "$seven_day_used" ] && [ -n "$cached_seven" ]; then
  seven_day_stale=1
  if is_expired "$cached_seven_reset"; then
    seven_day_used=0
    seven_day_reset=""
  else
    seven_day_used="$cached_seven"
    seven_day_reset="$cached_seven_reset"
  fi
fi

# Persist only genuinely fresh readings (at least one field not carried over),
# and only when they differ from what's already stored, so the file isn't
# rewritten on every statusLine render. A field restored from cache is written
# back verbatim rather than as the possibly-guessed value used for display.
if [ -n "$five_hour_stale" ]; then
  save_five="$cached_five"; save_five_reset="$cached_five_reset"
else
  save_five="$five_hour_used"; save_five_reset="$five_hour_reset"
fi
if [ -n "$seven_day_stale" ]; then
  save_seven="$cached_seven"; save_seven_reset="$cached_seven_reset"
else
  save_seven="$seven_day_used"; save_seven_reset="$seven_day_reset"
fi
if [ -z "$five_hour_stale" ] || [ -z "$seven_day_stale" ]; then
  new_cache="v2"$'\x1f'"${save_five}"$'\x1f'"${save_five_reset}"$'\x1f'"${save_seven}"$'\x1f'"${save_seven_reset}"
  old_cache="v2"$'\x1f'"${cached_five}"$'\x1f'"${cached_five_reset}"$'\x1f'"${cached_seven}"$'\x1f'"${cached_seven_reset}"
  if [ "$new_cache" != "$old_cache" ]; then
    mkdir -p "$(dirname "$limits_cache")" 2>/dev/null
    printf '%s\n' "$new_cache" > "$limits_cache" 2>/dev/null
  fi
fi

# The context bar shows how much of the window has been *consumed*, matching the
# two usage bars beside it, so all three read the same way: fuller = worse. Only
# the remaining percentage is reported, so invert it. Clamped in case rounding
# ever pushes it past either end.
remaining_display=$(round_pct "$remaining")
context_used_display=""
if [ -n "$remaining_display" ]; then
  context_used_display=$((100 - remaining_display))
  [ "$context_used_display" -lt 0 ] && context_used_display=0
  [ "$context_used_display" -gt 100 ] && context_used_display=100
fi
five_hour_display=$(round_pct "$five_hour_used")
seven_day_display=$(round_pct "$seven_day_used")

# Format a token count as e.g. "950", "15.5k", "1.2M"
format_tokens() {
  local n=$1
  if [ "$n" -ge 1000000 ]; then
    awk -v n="$n" 'BEGIN { printf "%.1fM", n / 1000000 }'
  elif [ "$n" -ge 1000 ]; then
    awk -v n="$n" 'BEGIN { printf "%.1fk", n / 1000 }'
  else
    printf '%d' "$n"
  fi
}

tokens_display=""
if [ -n "$input_tokens" ] || [ -n "$output_tokens" ]; then
  total_tokens=$(( ${input_tokens:-0} + ${output_tokens:-0} ))
  tokens_display=$(format_tokens "$total_tokens")
fi

# Bright/bold ANSI colors
DIM='\033[2m'
BOLD='\033[1m'
RESET='\033[0m'
CYAN='\033[1;96m'
GREEN='\033[1;92m'
YELLOW='\033[1;93m'
RED='\033[1;91m'
MAGENTA='\033[1;95m'

# Effort level color: cheaper/faster effort is greener, heavier is redder
effort_color=""
case "$effort" in
  low) effort_color="$GREEN" ;;
  medium) effort_color="$CYAN" ;;
  high) effort_color="$YELLOW" ;;
  xhigh|max) effort_color="$RED" ;;
esac

# Marker icons, built from explicit UTF-8 byte escapes so they don't depend on
# how this file itself happens to be saved/read
ICON_FAST=$(printf '\xe2\x9a\xa1')      # U+26A1  high voltage
ICON_THINK=$(printf '\xf0\x9f\xa7\xa0') # U+1F9E0 brain
ICON_STYLE=$(printf '\xf0\x9f\x8e\xa8') # U+1F3A8 artist palette

# Small markers for session state: fast mode, extended thinking, and a
# non-default output style. There is no field in the statusLine JSON for
# "a subagent is currently running" (that only exists in the separate
# subagentStatusLine hook, which renders the agent panel below the
# prompt), so it can't be reflected here.
markers=()
[ "$fast_mode" = "1" ] && markers+=("${YELLOW}${ICON_FAST}${RESET}")
[ "$thinking" = "1" ] && markers+=("${CYAN}${ICON_THINK}${RESET}")
if [ -n "$output_style" ] && [ "$output_style" != "default" ]; then
  markers+=("${MAGENTA}${ICON_STYLE}${output_style}${RESET}")
fi
markers_display=""
for m in "${markers[@]}"; do
  markers_display="${markers_display:+$markers_display }${m}"
done

# Thinking toggle: its own always-visible on/off segment, separate from
# the presence-only markers above.
if [ "$thinking" = "1" ]; then
  think_display="${CYAN}ON${RESET}"
else
  think_display="OFF"
fi

# Format session duration (ms) as e.g. "1h 05m", "12m 34s", "45s"
duration_display=""
if [ -n "$duration_ms" ]; then
  total_seconds=$((duration_ms / 1000))
  h=$((total_seconds / 3600))
  m=$(((total_seconds % 3600) / 60))
  s=$((total_seconds % 60))
  if [ "$h" -gt 0 ]; then
    duration_display=$(printf '%dh %02dm' "$h" "$m")
  elif [ "$m" -gt 0 ]; then
    duration_display=$(printf '%dm %02ds' "$m" "$s")
  else
    duration_display=$(printf '%ds' "$s")
  fi
fi

# Block-character progress bar (no '#'/'-' ASCII). Every cell is painted with a
# character from the shade ramp - light shade for untouched, then medium and dark
# shade for a cell that is partway filled, then the full block - so the bar reads
# as one continuous strip. Partial-width glyphs (the left-eighth blocks) were the
# obvious alternative but leave the rest of their cell blank, which draws as a gap
# between the solid head of the bar and the shaded tail.
#
# The three-per-cell ramp puts the resolution at ~4% rather than a cell's 12.5%,
# which is what keeps a 1% reading a faint tick instead of a whole solid block.
BAR_WIDTH=8
FILLED_CH='\xe2\x96\x88'  # U+2588 full block
EMPTY_CH='\xe2\x96\x91'   # U+2591 light shade
# Partway cells, indexed by how many thirds of the cell are filled. Index 0 is
# unused: a zero remainder means the cell is simply empty.
PARTIAL_CH=(
  ''
  '\xe2\x96\x92'  # U+2592 medium shade
  '\xe2\x96\x93'  # U+2593 dark shade
)

make_bar() {
  local pct=$1 width=$BAR_WIDTH steps units full part drawn bar i
  [ "$pct" -lt 0 ] && pct=0
  [ "$pct" -gt 100 ] && pct=100
  steps=$((width * 3))
  # Nearest step rather than truncating, which reported up to a full cell low
  units=$(( (pct * steps + 50) / 100 ))
  # Keep both ends of the bar meaningful, since rounding alone makes them lie:
  # a bar is only completely empty at 0 and only completely full at 100.
  [ "$pct" -gt 0 ] && [ "$units" -eq 0 ] && units=1
  [ "$pct" -lt 100 ] && [ "$units" -ge "$steps" ] && units=$((steps - 1))
  full=$((units / 3))
  part=$((units % 3))
  bar=""
  i=0
  while [ "$i" -lt "$full" ]; do bar="${bar}${FILLED_CH}"; i=$((i + 1)); done
  drawn=$full
  if [ "$part" -gt 0 ]; then
    bar="${bar}${PARTIAL_CH[$part]}"
    drawn=$((drawn + 1))
  fi
  # Pad to a constant width so the segments after the bar never shift around
  i=$drawn
  while [ "$i" -lt "$width" ]; do bar="${bar}${EMPTY_CH}"; i=$((i + 1)); done
  printf '%b' "$bar"
}

# Every bar on line 2 measures something consumed, so they share one scale:
# green up to 60%, yellow up to 85%, red above.
bar_color() {
  local pct=$1
  if [ "$pct" -gt 85 ]; then printf '%s' "$RED"
  elif [ "$pct" -gt 60 ]; then printf '%s' "$YELLOW"
  else printf '%s' "$GREEN"
  fi
}

# --- Line 1: model | directory | repo | Branch <name> ---
# Defaults for the git segments, so neither is ever blank:
#   in a repo, origin remote      -> "owner/name"      (green)
#   in a repo, no origin remote   -> "local"           (dim — it is a repo, just
#                                                       nothing to name it by)
#   not in a repo anywhere        -> "no repo"         (dim)
# Placeholders are dim and a detached HEAD is yellow, so neither can be misread
# as an ordinary repo or branch name.
repo_color="$GREEN"
branch_color="$GREEN"

if [ -z "$git_info" ]; then
  if [ -n "$git_dir" ]; then
    git_info="local"
  else
    git_info="no repo"
  fi
  repo_color="$DIM"
fi

# Applied after the defaults above so a remote-less repo found elsewhere is still
# marked as elsewhere
[ -n "$from_elsewhere" ] && git_info="${ICON_ELSEWHERE} ${git_info}"

case "$branch" in
  detached@*) branch_color="$YELLOW" ;;
  unknown)    branch_color="$DIM" ;;
esac

line1="${YELLOW}${model}${RESET} ${DIM}|${RESET} ${CYAN}${dir_display}${RESET}"
line1="${line1} ${DIM}|${RESET} ${repo_color}${git_info}${RESET}"
# Labelled to match line 2's "Label value" segments. Emitted whenever we're in a
# repo at all — the branch detection above guarantees a value in that case. With
# no repo, "no repo" already says everything a branch placeholder could.
if [ -n "$branch" ]; then
  line1="${line1} ${DIM}|${RESET} ${BOLD}Branch${RESET} ${branch_color}${branch}${RESET}"
fi

# --- Line 2: context bar | session (5h) usage bar | all-models (7d) usage bar | duration ---
segments=()

if [ -n "$context_used_display" ]; then
  color=$(bar_color "$context_used_display")
  bar=$(make_bar "$context_used_display")
  segments+=("${BOLD}Context${RESET} ${color}${bar}${RESET} ${color}${context_used_display}%${RESET}")
fi

if [ -n "$five_hour_display" ]; then
  color=$(bar_color "$five_hour_display")
  bar=$(make_bar "$five_hour_display")
  # '~' marks a value carried over from a previous session (see the rate-limit
  # cache above); it disappears once a live reading arrives.
  seg="${BOLD}Session${RESET} ${color}${bar}${RESET} ${color}${five_hour_stale:+~}${five_hour_display}%${RESET}"
  # Time left in the window, dim so it doesn't compete with the percentage
  if [ -n "$five_hour_reset" ] && [ -n "$now_epoch" ]; then
    countdown=$(format_countdown $((five_hour_reset - now_epoch)))
    [ -n "$countdown" ] && seg="${seg} ${DIM}${ICON_CLOCK}  ${countdown}${RESET}"
  fi
  segments+=("$seg")
fi

if [ -n "$seven_day_display" ]; then
  color=$(bar_color "$seven_day_display")
  bar=$(make_bar "$seven_day_display")
  seg="${BOLD}Weekly${RESET} ${color}${bar}${RESET} ${color}${seven_day_stale:+~}${seven_day_display}%${RESET}"
  # When the window ends, as a date rather than a countdown — it's usually days away
  if [ -n "$seven_day_reset" ]; then
    reset_date=$(format_reset_date "$seven_day_reset")
    [ -n "$reset_date" ] && seg="${seg} ${DIM}${ICON_CLOCK}  ${reset_date}${RESET}"
  fi
  segments+=("$seg")
fi

if [ -n "$effort" ]; then
  segments+=("${BOLD}Effort${RESET} ${effort_color}${effort}${RESET}")
fi

if [ -n "$markers_display" ]; then
  segments+=("${markers_display}")
fi

segments+=("${BOLD}Think${RESET} ${think_display}")

if [ -n "$tokens_display" ]; then
  segments+=("${BOLD}Tokens${RESET} ${tokens_display}")
fi

if [ -n "$duration_display" ]; then
  segments+=("${duration_display}")
fi

line2=""
for seg in "${segments[@]}"; do
  if [ -z "$line2" ]; then
    line2="$seg"
  else
    line2="${line2} ${DIM}|${RESET} ${seg}"
  fi
done

out="$line1"
if [ -n "$line2" ]; then
  out="${out}\n${line2}"
fi

printf '%b' "$out"
