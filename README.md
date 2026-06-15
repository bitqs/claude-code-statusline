# claude-code-statusline

A rate-limit-aware [statusline](https://docs.claude.com/en/docs/claude-code/statusline) for **Claude Code** — so you can see at a glance how much of your usage window is left and when it resets, without ever hitting a surprise limit mid-task.

```
📁 myapp │ Opus4.8 │ ctx🧠███▁▁▁▁▁▁▁30% │ 5h ⚡███████▁▁▁70% ⏳█████▁▁▁▁▁ 2h30m │ 7d ⚡█████▁▁▁▁▁50% ⏳█████▁▁▁▁▁ 3d11h
```

*(In a real terminal each bar is color-coded: green context meter, cyan quota bars, blue time bars.)*

## What it shows

Left to right:

| Segment | Meaning |
|---|---|
| `📁 dir` | Current workspace directory (basename) |
| `Opus4.8` | Model display name (spaces stripped) |
| `ctx🧠` | **Context-window usage** — read from the live transcript, auto-aware of 200k vs 1M models |
| `5h ⚡ … ⏳ …` | **5-hour window** — `⚡` remaining quota, `⏳` remaining time, plus a reset countdown |
| `7d ⚡ … ⏳ …` | **7-day window** — same, for the weekly limit |

The two-bar-per-window layout lets you compare *quota left* against *time left*. If `⚡` is draining faster than `⏳`, you're on pace to run out before the reset — slow down. If `⏳` is ahead, you've got headroom.

## Install

Needs `jq` and `date` (both standard on macOS/Linux). No other dependencies.

```bash
# 1. grab the script
curl -fsSL https://raw.githubusercontent.com/bitqs/claude-code-statusline/main/statusline.sh \
  -o ~/.claude/statusline.sh
chmod +x ~/.claude/statusline.sh
```

```jsonc
// 2. add to ~/.claude/settings.json
{
  "statusLine": {
    "type": "command",
    "command": "bash \"$HOME/.claude/statusline.sh\""
  }
}
```

Restart Claude Code (or it'll pick it up on the next render).

## How the rate-limit data works

Claude Code passes a JSON blob to the statusline command on stdin. Recent versions include a `rate_limits` object:

```jsonc
{
  "rate_limits": {
    "five_hour":  { "used_percentage": 30, "resets_at": 1750000000 },
    "seven_day":  { "used_percentage": 50, "resets_at": 1750500000 }
  }
}
```

The script reads `used_percentage` for the quota bars and computes the time bars from `resets_at` (5h = 18000s window, 7d = 604800s). On older Claude Code builds without `rate_limits`, those segments simply don't render — everything else still works.

The context meter reads the last usage line from the session transcript (`input + cache_creation + cache_read` tokens) and divides by the model's limit (1M for `[1m]` variants, else 200k).

## Customize

It's one readable Bash file. Common tweaks:

- **Bar width** — `make_bar` uses 10 cells; change the `* 10 / 100` math.
- **Colors** — ANSI codes inline: `32`=green, `36`=cyan, `34`=blue, `90`=gray.
- **Segment order** — segments are appended to `C`; `📁 dir` is prepended at the end. Reorder freely.
- **Drop a segment** — delete its block.

## License

MIT
