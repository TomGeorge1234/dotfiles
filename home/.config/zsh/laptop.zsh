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

# The GPU node, mila-gpu: a second job and Herdr machine, like mila-dev but with
# a GPU, made by `mila-herdr --gpu`. It ends at the next 1am, but at least
# 6 hours after it's asked for (see mila-gpu-until). Its Herdr core runs as
# session "gpu", so it doesn't share mila-dev's state in the home folder every
# node sees.
MILA_GPU_NAME=mila-gpu
MILA_GPU_FLAGS=(--gres=gpu:1 -c 4 --mem=32G --partition=main)

# Make sure a job is running: submit it if there is none, then wait until it
# starts. Usage: mila-job-named NAME [sbatch flags...]. Sets MILA_JOB, MILA_NODE
# and MILA_JOB_NEW (1 if this call submitted it) for the caller.
mila-job-named() {
  local name="$1" state; shift
  local query="squeue --me --name=$name --states=RUNNING,PENDING --noheader --format='%T %i %N'"

  MILA_JOB_NEW=0
  mila-login || return 1
  # RUNNING sorts before PENDING in reverse order, so a running job wins.
  state="$(ssh -n mila "$query" | sort -r | head -n 1)"
  if [[ -z "$state" ]]; then
    local jobid
    jobid="$(ssh -n mila "cd \$SCRATCH && sbatch --parsable ${(j: :)${(q)@}} --job-name=$name --wrap 'srun sleep infinity'")" || return 1
    [[ "$jobid" == <-> ]] || { echo "Job submission failed: $jobid" >&2; return 1; }
    echo "Submitted $name job $jobid ($*)."
    state="PENDING $jobid"
    MILA_JOB_NEW=1
  fi

  local said=
  while [[ "$state" != RUNNING* ]]; do
    [[ -n "$state" ]] || { echo "The $name job disappeared from the queue." >&2; return 1; }
    # Say what it's waiting for once (and again only if the state changes).
    [[ "$said" == "${state%% *}" ]] || { said="${state%% *}"; echo "Waiting for the $name job to start ($said)... Ctrl+C to stop waiting."; }
    sleep 5
    state="$(ssh -n mila "$query" | sort -r | head -n 1)"
  done
  MILA_JOB="${${(s: :)state}[2]}"
  MILA_NODE="${${(s: :)state}[3]}"
  echo "$name job $MILA_JOB is running on $MILA_NODE."
}

# Make sure the mila-dev job is running. Sets MILA_DEV_JOB and MILA_DEV_NODE.
mila-job() {
  mila-job-named "$MILA_DEV_NAME" "${MILA_DEV_FLAGS[@]}" || return 1
  MILA_DEV_JOB="$MILA_JOB"
  MILA_DEV_NODE="$MILA_NODE"
}

# Point Herdr at a Mila machine whose job runs: add it the first time (with
# its own core session), log in again if it needs one, and show a space there
# (the first one on it, or a new one named SPACE).
# Usage: mila-herdr-machine MACHINE SESSION SPACE
mila-herdr-machine() {
  local machine="$1" session="$2" name="$3" state why space

  state="$(hc machine ls --json | jq -r --arg m "$machine" '.machines[] | select(.name == $m) | .state')"
  why="$(hc machine ls --json | jq -r --arg m "$machine" '.machines[] | select(.name == $m) | .why // empty')"
  # A resubmitted job can land on another node, whose core Herdr doesn't know
  # ("a different core answers there"); `login` can't fix that, so forget the
  # old machine (its node's terminals ended with its job) and add it again.
  if [[ "$why" == *"different core"* ]]; then
    echo "$machine is on a new node; re-adding it to Herdr."
    hc machine rm "$machine" || return 1
    state=
  fi
  if [[ -z "$state" ]]; then
    echo "Adding $machine to Herdr (core session \"$session\")."
    hc machine add "$machine" --name "$machine" --session "$session" || return 1
  elif [[ "$state" != connected ]]; then
    echo "Herdr's connection to $machine is $state; reconnecting."
    hc machine login "$machine" || return 1
  fi
  space="$(herdr-app ls | jq -r --arg m "$machine" '[.spaces[] | select(.machine == $m)][0].id // empty')"
  if [[ -n "$space" ]]; then
    herdr-app do space.select --id "$space" >/dev/null
  else
    herdr-app do space.new --machine "$machine" --name "$name" >/dev/null
  fi
}

# Herdr on a Mila node: make sure the job runs, reconnect Herdr to the node,
# and show a space there. Run it from any terminal on the laptop.
#   mila-herdr [space]         the mila-dev node (default space name "mila")
#   mila-herdr --gpu [space]   the mila-gpu node (default space name "gpu")
# Once per laptop beforehand: `mila-job`, then `hc machine add mila-dev`
# (mila-gpu is added the first time `--gpu` runs).
mila-herdr() {
  if [[ "$1" == --gpu ]]; then
    shift
    mila-gpu-job || return 1
    mila-herdr-machine "$MILA_GPU_NAME" gpu "${1:-gpu}"
    return
  fi
  mila-job || return 1
  mila-herdr-machine "$MILA_DEV_NAME" default "${1:-mila}"
}

# When the GPU job should end: the next 1am, but at least 6 hours from now.
# So started at noon it ends at 1am; at 11pm or midnight, 6 hours later; at
# 2am, the next night's 1am. Prints epoch seconds.
mila-gpu-until() {
  local now day t
  now="$(date +%s)"
  day="$(date +%Y-%m-%d)"
  t="$(date -j -f '%Y-%m-%d %H:%M:%S' "$day 01:00:00" +%s)"
  (( t <= now )) && t="$(date -j -v+1d -f '%Y-%m-%d %H:%M:%S' "$day 01:00:00" +%s)"
  (( t < now + 6 * 3600 )) && t=$(( now + 6 * 3600 ))
  echo "$t"
}

# Make sure the mila-gpu job is running (MILA_GPU_FLAGS). A new job asks for
# time until mila-gpu-until; once it starts, its limit is cut so it still ends
# then (the queue wait would otherwise push the end later). A job already
# running is left as it is. End it early: ssh mila 'scancel --me --name=mila-gpu'
mila-gpu-job() {
  local until mins
  until="$(mila-gpu-until)"
  mins=$(( (until - $(date +%s) + 59) / 60 ))
  mila-job-named "$MILA_GPU_NAME" "${MILA_GPU_FLAGS[@]}" --time="$mins" || return 1
  (( MILA_JOB_NEW )) || return 0
  # It started moments ago (the wait polls every 5 s): a minute covers that.
  mins=$(( (until - $(date +%s) + 59) / 60 + 1 ))
  if ssh -n mila "scontrol update JobId=$MILA_JOB TimeLimit=$mins"; then
    echo "It ends at $(date -r "$until" '+%a %H:%M')."
  else
    echo "Couldn't shorten its time limit; it ends up to the queue wait after $(date -r "$until" '+%a %H:%M')." >&2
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
