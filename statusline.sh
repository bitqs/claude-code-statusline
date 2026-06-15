#!/bin/bash
# claude-code-statusline — a rate-limit-aware statusline for Claude Code.
#
# Shows, left to right:
#   📁 dir      current workspace directory (basename)
#   model       model display name, spaces stripped (e.g. Opus4.8)
#   ctx🧠       context-window usage bar (from the transcript; 200k or 1M aware)
#   5h ⚡/⏳     5-hour window: remaining quota bar + remaining-time bar + reset countdown
#   7d ⚡/⏳     7-day  window: remaining quota bar + remaining-time bar + reset countdown
#
# Install:
#   1. Copy this file somewhere, e.g. ~/.claude/statusline.sh
#   2. chmod +x ~/.claude/statusline.sh
#   3. In ~/.claude/settings.json add:
#        "statusLine": { "type": "command", "command": "bash \"$HOME/.claude/statusline.sh\"" }
#   Needs: jq, date. No other dependencies.

INPUT=$(cat)

# dim vertical divider between sections
DIV=$(printf '\033[90m│\033[0m')

# 10-cell two-tone block bar: filled part in <col>, remaining in gray (90).
make_bar() {
  local pct=$1 col=$2 filled empty i out
  filled=$(( pct * 10 / 100 ))
  [ "$filled" -lt 0 ] && filled=0
  [ "$filled" -gt 10 ] && filled=10
  empty=$(( 10 - filled ))
  out="\033[${col}m"
  for i in $(seq 1 $filled); do out="${out}█"; done
  out="${out}\033[90m"
  for i in $(seq 1 $empty);  do out="${out}█"; done
  out="${out}\033[0m"
  printf '%b' "$out"
}

# Clamp an integer to 0-100.
clamp100() {
  local v=$1
  [ "$v" -lt 0 ] && v=0
  [ "$v" -gt 100 ] && v=100
  printf '%d' "$v"
}

C=""

# --- model name (spaces stripped, leading "Claude " dropped) ---
MODEL=$(printf '%s' "$INPUT" | jq -r '.model.display_name // empty')
MODEL=${MODEL#Claude }
MODEL=${MODEL// /}
[ -n "$MODEL" ] && C="$MODEL"

# --- context window usage (🧠, green) — from transcript ---
# ctx tokens = last usage line's input + cache_creation + cache_read.
# limit = 1M for a [1m] model variant, else 200k. Number/bar = used%.
TRANSCRIPT=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty')
if [ -n "$TRANSCRIPT" ] && [ -f "$TRANSCRIPT" ]; then
  U=$(tail -n 120 "$TRANSCRIPT" | grep '"cache_read_input_tokens"' | tail -1)
  if [ -n "$U" ]; then
    CTX_TOK=$(printf '%s' "$U" | jq -r '(.message.usage // .usage) | ((.input_tokens//0)+(.cache_creation_input_tokens//0)+(.cache_read_input_tokens//0))' 2>/dev/null)
    [ -z "$CTX_TOK" ] && CTX_TOK=0
    MID=$(printf '%s' "$INPUT" | jq -r '.model.id // .model.display_name // empty')
    case "$MID" in *1m*|*1M*) LIMIT=1000000 ;; *) LIMIT=200000 ;; esac
    CTX_USED=$(clamp100 $(( CTX_TOK * 100 / LIMIT )))
    s=$(printf '\033[32mctx🧠\033[0m%s%d%%' "$(make_bar "$CTX_USED" 32)" "$CTX_USED")
    [ -n "$C" ] && C="$C  $DIV  $s" || C="$s"
  fi
fi

NOW=$(date +%s)

FH_PCT=$(printf '%s' "$INPUT" | jq -r '.rate_limits.five_hour.used_percentage // empty')
FH_RESET=$(printf '%s' "$INPUT" | jq -r '.rate_limits.five_hour.resets_at // empty')
SD_PCT=$(printf '%s' "$INPUT" | jq -r '.rate_limits.seven_day.used_percentage // empty')
SD_RESET=$(printf '%s' "$INPUT" | jq -r '.rate_limits.seven_day.resets_at // empty')

# Per-window reset countdown text + elapsed-percent.
FH_CD_TEXT=""; FH_ELAPSED=""
if [ -n "$FH_RESET" ]; then
  REMAIN=$(( FH_RESET - NOW ))
  if [ "$REMAIN" -le 0 ]; then
    FH_ELAPSED=100; FH_CD_TEXT="now"
  else
    FH_ELAPSED=$(clamp100 $(( (18000 - REMAIN) * 100 / 18000 )))
    FH_CD_TEXT=$(printf '%dh%02dm' $(( REMAIN / 3600 )) $(( (REMAIN % 3600) / 60 )))
  fi
fi
SD_CD_TEXT=""; SD_ELAPSED=""
if [ -n "$SD_RESET" ]; then
  REMAIN=$(( SD_RESET - NOW ))
  if [ "$REMAIN" -le 0 ]; then
    SD_ELAPSED=100; SD_CD_TEXT="now"
  else
    SD_ELAPSED=$(clamp100 $(( (604800 - REMAIN) * 100 / 604800 )))
    SD_CD_TEXT=$(printf '%dd%02dh' $(( REMAIN / 86400 )) $(( (REMAIN % 86400) / 3600 )))
  fi
fi

# One group per window: ⚡ remaining quota (cyan) + ⏳ remaining time (blue) + countdown.
add_group() {  # $1 label  $2 qbar  $3 q%  $4 tbar  $5 t%  $6 countdown
  local s
  s=$(printf '%s \033[36m⚡\033[0m%s%d%% \033[34m⏳\033[0m%s %s' \
      "$1" "$2" "$3" "$4" "$6")
  [ -n "$C" ] && C="$C  $DIV  $s" || C="$s"
}

if [ -n "$FH_PCT" ]; then
  FH_USED=$(clamp100 "$(printf '%.0f' "$FH_PCT")")
  Q=$(( 100 - FH_USED )); T=$(( 100 - ${FH_ELAPSED:-0} ))
  add_group "5h" "$(make_bar "$Q" 36)" "$Q" "$(make_bar "$T" 34)" "$T" "${FH_CD_TEXT:-?}"
fi

if [ -n "$SD_PCT" ]; then
  SD_USED=$(clamp100 "$(printf '%.0f' "$SD_PCT")")
  Q=$(( 100 - SD_USED )); T=$(( 100 - ${SD_ELAPSED:-0} ))
  add_group "7d" "$(make_bar "$Q" 36)" "$Q" "$(make_bar "$T" 34)" "$T" "${SD_CD_TEXT:-?}"
fi

# --- current dir basename (📁) — prepended to the front ---
DIR=$(printf '%s' "$INPUT" | jq -r '.workspace.current_dir // .cwd // empty')
LOC=""
[ -n "$DIR" ] && LOC=$(printf '\033[90m📁%s\033[0m' "$(basename "$DIR")")

PARTS=""
[ -n "$LOC" ] && PARTS="$LOC"
if [ -n "$C" ]; then
  [ -n "$PARTS" ] && PARTS="$PARTS  $DIV  $C" || PARTS="$C"
fi
printf '%s' "$PARTS"
