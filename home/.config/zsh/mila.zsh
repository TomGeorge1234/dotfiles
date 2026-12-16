# Mila-cluster-only zsh config (login and compute nodes). Sourced from ~/.zshrc.

# Slurm convenience
alias sq="squeue -u $USER"
alias si="sinfo"

# Bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"
