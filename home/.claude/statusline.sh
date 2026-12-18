#!/bin/sh
# Status line: model | dir | git branch (* if dirty) | context used
input=$(cat)

model=$(echo "$input" | jq -r '.model.display_name // "?"')
dir=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // "."')
ctx=$(echo "$input" | jq -r '.context_window.used_percentage // empty | floor')

out=$(printf '\033[35m%s\033[0m  \033[34m%s\033[0m' "$model" "$(basename "$dir")")

if branch=$(git -C "$dir" --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null); then
    dirty=""
    [ -n "$(git -C "$dir" --no-optional-locks status --porcelain 2>/dev/null | head -1)" ] && dirty="*"
    out="$out $(printf '\033[32m%s%s\033[0m' "$branch" "$dirty")"
fi

if [ -n "$ctx" ]; then
    if [ "$ctx" -ge 80 ]; then c=31; elif [ "$ctx" -ge 50 ]; then c=33; else c=90; fi
    out="$out $(printf '\033[%sm%s%% ctx\033[0m' "$c" "$ctx")"
fi

printf '%s\n' "$out"
