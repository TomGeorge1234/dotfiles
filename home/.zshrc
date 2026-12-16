# ==============================================================================
# 🚀 ZSH Configuration Startup (Unified & Optimized)
# ==============================================================================

# --- Oh-My-Zsh Core ---
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"

# Plugins
# zsh-autosuggestions and zsh-syntax-highlighting are cloned into
# ~/.oh-my-zsh/custom/plugins by bootstrap.sh (not bundled with oh-my-zsh).
# zsh-syntax-highlighting must come LAST so it can wrap everything else.
plugins=(git tmux z python zsh-autosuggestions zsh-syntax-highlighting)

# --- Path Management ---
export PATH="$HOME/.local/bin:$PATH"
export PATH="$HOME/.bun/bin:$PATH"

# --- Git Alias ---
gacp() {
  git add -A && git commit -m "$1" && git push
}

# --- Machine-specific config ---
# Mila nodes are named login-* and cn-*. Match on those, not on "mila":
# the laptop's hostname (Mac.office1.mila.quebec) contains "mila" too.
case "${HOST%%.*}" in
  login-*|cn-*) source "$HOME/.config/zsh/mila.zsh" ;;
  *) [[ "$OSTYPE" == darwin* ]] && source "$HOME/.config/zsh/laptop.zsh" ;;
esac

# --- Initialize Oh-My-Zsh ---
source $ZSH/oh-my-zsh.sh
