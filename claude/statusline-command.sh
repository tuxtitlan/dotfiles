#!/usr/bin/env bash
# Claude Code status line — agnoster-inspired
# Reads JSON from stdin and outputs a formatted status line

input=$(cat)

user=$(whoami)
host=$(hostname -s)
cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // empty')
[ -z "$cwd" ] && cwd=$(pwd)
# Abbreviate home directory as ~
cwd="${cwd/#$HOME/~}"

model=$(echo "$input" | jq -r '.model.display_name // empty')
remaining=$(echo "$input" | jq -r '.context_window.remaining_percentage // empty')

# Git branch (skip optional locks)
branch=$(GIT_OPTIONAL_LOCKS=0 git -C "${cwd/#\~/$HOME}" rev-parse --abbrev-ref HEAD 2>/dev/null)

# Build the status line
printf "\033[34m%s@%s\033[0m:\033[36m%s\033[0m" "$user" "$host" "$cwd"

if [ -n "$branch" ]; then
  printf " \033[33m(%s)\033[0m" "$branch"
fi

if [ -n "$model" ]; then
  printf " \033[35m[%s]\033[0m" "$model"
fi

if [ -n "$remaining" ]; then
  printf " \033[32mctx:%s%%\033[0m" "$(printf '%.0f' "$remaining")"
fi

# Ponytail level (flag file written by the ponytail plugin hooks)
pt=$(tr -d '[:space:]' < "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/.ponytail-active" 2>/dev/null)
if [ -n "$pt" ] && [ "$pt" != "off" ]; then
  printf " \033[31mponytail:%s\033[0m" "$pt"
fi

printf "\n"
