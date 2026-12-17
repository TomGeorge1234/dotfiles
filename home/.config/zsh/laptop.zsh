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

# One long-lived CPU job, named mila-dev, is the "dev node": `mila code` opens
# VS Code on it and `ssh mila-dev` reaches it. It is named mila-dev, not
# mila-code, so one-off `mila code --alloc ...` jobs (which milatools names
# mila-code) are never mistaken for it.
MILA_DEV_NAME=mila-dev
MILA_DEV_FLAGS=(-c 4 --mem=16G --time=5-00:00:00 --partition=main-cpu)

# Make sure the shared ssh connection to Mila works, logging in again (2FA) if
# not. After sleep or a network change the connection can look alive while the
# network under it is gone, so probe it with a real command; if that does not
# answer within 8 seconds, close it and log in again. (perl stands in for
# `timeout`, which macOS lacks.)
mila-login() {
  if ssh -O check mila 2>/dev/null && ! perl -e 'alarm 8; exec @ARGV' ssh -n mila true 2>/dev/null; then
    echo "The Mila connection is stale; closing it and logging in again."
    ssh -O exit mila 2>/dev/null
  fi
  ssh -O check mila 2>/dev/null || ssh mila true
}

# Make sure the mila-dev job is running: submit it if there is none, then wait
# until it starts. Sets MILA_DEV_JOB and MILA_DEV_NODE for the caller.
mila-job() {
  local state
  local query="squeue --me --name=$MILA_DEV_NAME --states=RUNNING,PENDING --noheader --format='%T %i %N'"

  mila-login || return 1
  # RUNNING sorts before PENDING in reverse order, so a running job wins.
  state="$(ssh -n mila "$query" | sort -r | head -n 1)"
  if [[ -z "$state" ]]; then
    local jobid
    jobid="$(ssh -n mila "cd \$SCRATCH && sbatch --parsable ${(j: :)${(q)MILA_DEV_FLAGS[@]}} --job-name=$MILA_DEV_NAME --wrap 'srun sleep infinity'")" || return 1
    [[ "$jobid" == <-> ]] || { echo "Job submission failed: $jobid" >&2; return 1; }
    echo "Submitted $MILA_DEV_NAME job $jobid (${MILA_DEV_FLAGS[*]})."
    state="PENDING $jobid"
  fi

  local said=
  while [[ "$state" != RUNNING* ]]; do
    [[ -n "$state" ]] || { echo "The $MILA_DEV_NAME job disappeared from the queue." >&2; return 1; }
    # Say what it's waiting for once (and again only if the state changes).
    [[ "$said" == "${state%% *}" ]] || { said="${state%% *}"; echo "Waiting for the $MILA_DEV_NAME job to start ($said)... Ctrl+C to stop waiting."; }
    sleep 5
    state="$(ssh -n mila "$query" | sort -r | head -n 1)"
  done
  MILA_DEV_JOB="${${(s: :)state}[2]}"
  MILA_DEV_NODE="${${(s: :)state}[3]}"
  echo "$MILA_DEV_NAME job $MILA_DEV_JOB is running on $MILA_DEV_NODE."
}

# Herdr on the mila-dev node: make sure the job runs, reconnect Herdr to the
# node, and show a space there (the first one on mila-dev, or a new one named
# after the argument, default "mila"). Run it from any terminal on the laptop.
# Once per laptop beforehand: `mila-job`, then `hc machine add mila-dev`.
mila-herdr() {
  local name="${1:-mila}" state space

  mila-job || return 1
  state="$(hc machine ls --json | jq -r --arg m "$MILA_DEV_NAME" '.machines[] | select(.name == $m) | .state')"
  if [[ -z "$state" ]]; then
    echo "Herdr doesn't know $MILA_DEV_NAME yet. Once per laptop: hc machine add $MILA_DEV_NAME" >&2
    return 1
  fi
  if [[ "$state" != connected ]]; then
    echo "Herdr's connection to $MILA_DEV_NAME is $state; reconnecting."
    hc machine login "$MILA_DEV_NAME" || return 1
  fi
  space="$(herdr-app ls | jq -r --arg m "$MILA_DEV_NAME" '[.spaces[] | select(.machine == $m)][0].id // empty')"
  if [[ -n "$space" ]]; then
    herdr-app do space.select --id "$space" >/dev/null
  else
    herdr-app do space.new --machine "$MILA_DEV_NAME" --name "$name" >/dev/null
  fi
}

# Wrapper around the `mila` CLI:
#   mila code <path> [flags]   VS Code on the mila-dev node, starting the job if needed
#   mila code <path> --alloc … a separate one-off job instead (e.g. a GPU), as plain milatools does
#   mila recode <path>         same as `mila code <path>` (kept for muscle memory)
mila() {
  if [[ "$1" == "code" || "$1" == "recode" ]]; then
    shift
    local arg
    for arg in "$@"; do
      case "$arg" in
        --alloc|--salloc|--sbatch|--job|--node) command mila code "$@"; return ;;
      esac
    done
    mila-job || return 1
    command mila code "$@" --job "$MILA_DEV_JOB"
  else
    command mila "$@"
  fi
}
