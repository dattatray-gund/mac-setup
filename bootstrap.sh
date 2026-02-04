#!/usr/bin/env bash
set -euo pipefail

###############################################################################
# MacBook Developer Bootstrap
# Goal  : One-command, fully automated dev environment
###############################################################################

# -----------------------------------------------------------------------------
# Global configuration
# -----------------------------------------------------------------------------
LOG_PREFIX="[BOOTSTRAP]"
SDKMAN_DIR="$HOME/.sdkman"
NVM_DIR="$HOME/.nvm"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SDK_FILE="$SCRIPT_DIR/Sdkfile"
BREW_FILE="$SCRIPT_DIR/Brewfile"

# -----------------------------------------------------------------------------
# Utility functions
# -----------------------------------------------------------------------------
log() {
  echo "🔹 $LOG_PREFIX $1"
}

step() {
  echo
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "▶ $1"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

command_exists() {
  command -v "$1" &>/dev/null
}

# -----------------------------------------------------------------------------
# Setup functions
# -----------------------------------------------------------------------------

setup_sudo() {
  step "Requesting administrator privileges"
  sudo -v
  # Keep sudo alive
  while true; do
    sudo -n true
    sleep 60
    kill -0 "$$" || exit
  done 2>/dev/null &
}

setup_homebrew() {
  step "Setting up Homebrew"
  if ! command_exists brew; then
    log "Homebrew not found. Installing..."
    NONINTERACTIVE=1 /bin/bash -c \
      "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  else
    log "Homebrew already installed"
  fi

  # Load brew (Apple Silicon + Intel)
  if [ -x "/opt/homebrew/bin/brew" ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x "/usr/local/bin/brew" ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi

  log "Updating Homebrew"
  brew update || true
  brew upgrade || true

  if [ -f "$BREW_FILE" ]; then
    log "Installing tools via Brewfile"
    brew bundle --file="$BREW_FILE" || true
  fi
}

setup_zsh() {
  step "Setting up Oh My Zsh"
  if [ ! -d "$HOME/.oh-my-zsh" ]; then
    RUNZSH=no CHSH=no sh -c \
      "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    log "Oh My Zsh installed"
  else
    log "Oh My Zsh already present"
  fi

  local zsh_custom
  zsh_custom="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"

  if [ ! -d "$zsh_custom/themes/powerlevel10k" ]; then
    log "Installing Powerlevel10k theme"
    git clone --depth=1 https://github.com/romkatv/powerlevel10k.git \
      "$zsh_custom/themes/powerlevel10k"
  fi

  if [ ! -d "$zsh_custom/plugins/zsh-autosuggestions" ]; then
    log "Installing zsh-autosuggestions"
    git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions \
      "$zsh_custom/plugins/zsh-autosuggestions"
  fi

  if [ ! -d "$zsh_custom/plugins/zsh-syntax-highlighting" ]; then
    log "Installing zsh-syntax-highlighting"
    git clone --depth=1 https://github.com/zsh-users/zsh-syntax-highlighting.git \
      "$zsh_custom/plugins/zsh-syntax-highlighting"
  fi

  if [ -f "$HOME/.zshrc" ]; then
    log "Configuring .zshrc theme and plugins"
    perl -0pi -e 's/^ZSH_THEME=.*$/ZSH_THEME="powerlevel10k\/powerlevel10k"/m' "$HOME/.zshrc"
    perl -0pi -e 's/^plugins=\(([^)]*)\)/plugins=(git zsh-autosuggestions zsh-syntax-highlighting)/m' "$HOME/.zshrc"
  else
    log ".zshrc not found. Skipping theme configuration."
  fi
}

setup_shell_aliases() {
  step "Configuring shell aliases"
  local zshrc_local="$HOME/.zshrc.local"

  if [ ! -f "$zshrc_local" ]; then
    cat >"$zshrc_local" <<'EOF'
# Local aliases (safe defaults)
alias python=python3
alias pip=pip3
alias gs='git status -sb'
alias gp='git pull --rebase'
alias gco='git checkout'
alias gb='git branch'
EOF
  fi

  if [ -f "$HOME/.zshrc" ]; then
    if ! grep -Eq '^\s*(source\s+~\/\.zshrc\.local|\[\[\s*-f\s+~\/\.zshrc\.local\s*\]\])' "$HOME/.zshrc"; then
      printf '\n# Load local aliases\n[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local\n' >>"$HOME/.zshrc"
    fi
  fi
}

setup_sdkman() {
  step "Setting up SDKMAN"
  export SDKMAN_NON_INTERACTIVE=true
  export SDKMAN_DIR

  if [ ! -d "$SDKMAN_DIR" ]; then
    log "Installing SDKMAN..."
    curl -s "https://get.sdkman.io" | bash
  fi

  export SDKMAN_DIR="$HOME/.sdkman"
  
  # sdkman-init.sh might reference unbound variables like ZSH_VERSION
  set +u
  [[ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]] && source "$HOME/.sdkman/bin/sdkman-init.sh"
  set -u


  # shellcheck source=/dev/null
  # source "$SDKMAN_DIR/bin/sdkman-init.sh"

  if ! command_exists sdk; then
    log "SDKMAN not available in this shell. Skipping SDK installations."
    return 0
  fi

  if [ -f "$SDK_FILE" ]; then
    log "Installing candidates from $SDK_FILE"
    while read -r line || [[ -n "$line" ]]; do
      # Ignore comments and empty lines
      line="${line%%#*}"
      line="$(echo "$line" | xargs)"
      [[ "$line" =~ ^#.*$ ]] && continue
      [[ -z "$line" ]] && continue
      
      log "Installing $line..."
      # shellcheck disable=SC2086
      sdk install $line || true
    done < "$SDK_FILE"

    # Set first java entry as default if available
#    local first_java
#    first_java=$(grep "^java " "$SDK_FILE" | head -n 1 | awk '{print $2}')
#    if [ -n "$first_java" ]; then
#      log "Setting $first_java as default"
#      sdk default java "$first_java"
#      sdk use java "$first_java"
#    fi
  else
    log "$SDK_FILE not found. Skipping SDK installations."
  fi
}

setup_node() {
  step "Setting up Node.js environment"
  mkdir -p "$NVM_DIR"
  export NVM_DIR

  local nvm_sh
  if [ -s "/opt/homebrew/opt/nvm/nvm.sh" ]; then
    nvm_sh="/opt/homebrew/opt/nvm/nvm.sh"
  elif [ -s "/usr/local/opt/nvm/nvm.sh" ]; then
    nvm_sh="/usr/local/opt/nvm/nvm.sh"
  fi

  if [ -n "${nvm_sh:-}" ]; then
    # shellcheck source=/dev/null
    source "$nvm_sh"
    nvm install --lts || true
    nvm use --lts
    nvm alias default 'lts/*'
    corepack enable || true
  else
    log "nvm not found. Please ensure it's installed via Homebrew."
  fi
}

setup_git() {
  step "Applying Git best-practice configuration"

  local current_user_name
  current_user_name=$(git config --global user.name || echo "Dattatray Gund")
  local current_user_email
  current_user_email=$(git config --global user.email || echo "dattatraygund@gmail.com")
  local git_user_name="$current_user_name"
  local git_user_email="$current_user_email"

  if [ -t 0 ]; then
    echo "Please enter your Git details (leave blank to use current/default):"
    read -r -p "Full Name [$current_user_name]: " git_user_name
    read -r -p "Email Address [$current_user_email]: " git_user_email
  else
    log "Non-interactive shell detected. Using existing/default Git identity."
  fi

  git_user_name=${git_user_name:-$current_user_name}
  git_user_email=${git_user_email:-$current_user_email}

  log "Setting Git user to: $git_user_name <$git_user_email>"
  git config --global user.name "$git_user_name"
  git config --global user.email "$git_user_email"

  local git_kv
  local git_aliases
  git_kv=(
    "init.defaultBranch|main"
    "pull.rebase|false"
    "rebase.autoStash|true"
    "push.default|simple"
    "push.autoSetupRemote|true"
    "core.autocrlf|input"
    "core.safecrlf|warn"
    "diff.colorMoved|zebra"
    "merge.conflictstyle|zdiff3"
    "rerere.enabled|true"
  )
  git_aliases=(
    "st|status"
    "co|checkout"
    "br|branch"
    "cm|commit"
    "last|log -1 HEAD"
    "lg|log --oneline --graph --decorate --all"
  )

  local item key value
  for item in "${git_kv[@]}"; do
    key="${item%%|*}"
    value="${item#*|}"
    git config --global "$key" "$value"
  done

  for item in "${git_aliases[@]}"; do
    key="${item%%|*}"
    value="${item#*|}"
    git config --global "alias.$key" "$value"
  done
}

setup_workspace() {
  step "Creating development workspace"
  mkdir -p ~/Documents/workspaces/{idea,code,sublime,playground,podman}
}

setup_macos() {
  step "Applying macOS defaults"
  defaults write com.apple.finder AppleShowAllFiles YES
  killall Finder || true
}

main() {
  setup_sudo
  setup_homebrew
  setup_zsh
  setup_shell_aliases
  setup_sdkman
  setup_node
  setup_git
  setup_workspace
  setup_macos

  step "Bootstrap completed successfully"
  echo "• SDKs installed via Sdkfile"
  echo "• Node.js LTS via nvm"
  echo "• Git configured"
  echo "• Tooling installed via Brewfile"
  echo
  echo "👉 Restart terminal"
  echo "👉 Open Docker Desktop / Podman Desktop / JetBrains Toolbox once"
  echo "👉 Ready to work 🚀"
}

main "$@"
