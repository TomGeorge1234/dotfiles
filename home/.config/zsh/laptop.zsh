# Laptop-only zsh config (macOS). Sourced from ~/.zshrc.

# NVM lazy load
export NVM_DIR="$HOME/.nvm"
nvm() {
  unset -f nvm
  [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
  [ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"
  nvm "$@"
}

# Python / pipx
export PATH="$PATH:$HOME/Library/Python/3.9/bin"

# ---------------------------------------------------------------------------
# Mila cluster
# ---------------------------------------------------------------------------

# Wrapper around the `mila` CLI:
#   mila code <path> [flags]   adds default resources unless you pass --alloc/--salloc/--sbatch
#   mila recode <path>         reconnects to a running mila-code job instead of allocating a new one
mila() {
  if [[ "$1" == "code" ]]; then
    shift
    local arg has_alloc=0
    for arg in "$@"; do
      case "$arg" in
        --alloc|--salloc|--sbatch) has_alloc=1; break ;;
      esac
    done
    if (( has_alloc )); then
      command mila code "$@"
    else
      command mila code "$@" --alloc --mem=16G --time=8:00:00
    fi
  elif [[ "$1" == "recode" ]]; then
    shift
    local JOB_ID=$(ssh mila "squeue -u \$USER --name=mila-code -h -o %i" | head -n 1)
    if [ -z "$JOB_ID" ]; then
      echo "No active mila-code job found."
      return 1
    fi
    echo "Found mila-code running on Job ID $JOB_ID. Reconnecting..."
    command mila code "$1" --job "$JOB_ID"
  else
    command mila "$@"
  fi
}
