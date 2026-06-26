# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

claude-code-statusline — a rate-limit-aware statusline for Claude Code: shows context-window
usage + 5h/7d quota & reset countdowns, so you never hit a surprise limit mid-task.
repo `bitqs/claude-code-statusline`

## Segments (left→right)

`📁 dir` · `Model` · `ctx🧠` (context usage, auto 200k/1M aware, read from live transcript) ·
`5h ⚡quota ⏳time` · `7d ⚡quota ⏳time` (reset countdowns).

## 注意

这是**公开发布的 statusline 脚本**;实际机器上跑的是 `~/.claude/statusline-combo.sh`
(组合了 caveman + slime HUD)。改这里 ≠ 改本机生效脚本 — 别混淆两者。
