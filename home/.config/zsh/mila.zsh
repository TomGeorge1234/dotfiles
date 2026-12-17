# Mila-cluster-only zsh config (login and compute nodes). Sourced from ~/.zshrc.

# Slurm convenience
alias sq="squeue -u $USER"
alias si="sinfo"

# Bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# `code [path]` from a terminal that isn't VS Code's own (e.g. a Herdr terminal
# on the mila-dev node): print a link that opens the folder in VS Code on
# whichever laptop you're at, over its `ssh mila-dev`. Inside a VS Code
# terminal, the real `code` is used.
code() {
  if [[ -n "$VSCODE_IPC_HOOK_CLI" ]]; then
    command code "$@"
    return
  fi
  local target="${${1:-.}:A}"
  local url="vscode://vscode-remote/ssh-remote+mila-dev${target}"
  # OSC 8 makes the text a link in terminals that support it (Herdr does);
  # the bare URL is printed too, to copy or pass to `open` on the laptop.
  printf 'Open in VS Code: \e]8;;%s\e\\%s\e]8;;\e\\\n' "$url" "$target"
  printf '%s\n' "$url"
}

# Mila's umask (002) makes files git rewrites group-writable, and ssh refuses
# a config others can write ("Bad owner or permissions"): keep it private.
chmod go-w "$HOME/.dotfiles/home/.ssh/config" 2>/dev/null
