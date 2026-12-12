#!/usr/bin/env bash
# bootstrap.sh — one-command machine restore (macOS / Linux)
#
#   git clone https://github.com/tuxtitlan/dotfiles.git ~/dev/dotfiles
#   cd ~/dev/dotfiles && ./bootstrap.sh
#
# Idempotent: re-running skips work that is already done. Existing real files
# at symlink destinations are backed up once to <name>.backup (deterministic —
# re-runs never create duplicate backups).
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ---------------------------------------------------------------- OS detection
OS="$(uname -s)"
case "$OS" in
  Darwin) IS_MAC=1 ;;
  Linux) IS_MAC=0 ;;
  *)
    echo "ERROR: unsupported OS: $OS (macOS and Linux only)" >&2; exit 1
    ;;
esac

info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

# -------------------------------------------------------------- prerequisites
if [ "$IS_MAC" = 1 ]; then
  if ! xcode-select -p >/dev/null 2>&1; then
    info "Installing Xcode Command Line Tools (a dialog may appear)..."
    info "Waiting for installation to finish — Ctrl-C to abort if you cancelled the dialog."
    xcode-select --install || true
    until xcode-select -p >/dev/null 2>&1; do sleep 5; done
  fi

  # Full Xcode: some Brewfile formulae (swiftlint) refuse to build with CLT only.
  # Runs before Homebrew so its sudo also primes the NONINTERACTIVE installer.
  XCODE_DEV="/Applications/Xcode.app/Contents/Developer"
  if [ ! -x "$XCODE_DEV/usr/bin/xcodebuild" ]; then
    info "Full Xcode is required (Brewfile formulae such as swiftlint). Opening the App Store..."
    info "Install Xcode there; waiting for it to finish — Ctrl-C to abort."
    open "macappstore://apps.apple.com/app/id497799835"
    # The App Store placeholder bundle lacks xcodebuild until the install completes.
    until [ -x "$XCODE_DEV/usr/bin/xcodebuild" ]; do sleep 10; done
  fi
  if [ "$(xcode-select -p 2>/dev/null)" != "$XCODE_DEV" ]; then
    info "Selecting Xcode as the active developer directory (sudo)..."
    sudo xcode-select -s "$XCODE_DEV"
  fi
  if ! xcodebuild -license check >/dev/null 2>&1; then
    info "Accepting the Xcode license (sudo)..."
    sudo xcodebuild -license accept
  fi
  if ! xcodebuild -checkFirstLaunchStatus >/dev/null 2>&1; then
    info "Installing Xcode first-launch components (sudo)..."
    sudo xcodebuild -runFirstLaunch
  fi
else
  for cmd in curl git; do
    command -v "$cmd" >/dev/null 2>&1 || {
      echo "ERROR: '$cmd' is required. Install it first (e.g. apt install build-essential curl git)" >&2
      exit 1
    }
  done
fi

# ------------------------------------------------------------------- Homebrew
# Pinned installer with integrity verification (no blind curl-pipe).
BREW_INSTALL_COMMIT="280cbc9adffcbdef15dd1c9d991ef2d1dd7cfc9c"
BREW_INSTALL_SHA256="f3e91784ffeda32bc397de7acc1154724cc47522a459c9ac656cca176eeba457"

brew_env() {
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
    eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
  fi
}

brew_env
if ! command -v brew >/dev/null 2>&1; then
  info "Installing Homebrew (pinned installer ${BREW_INSTALL_COMMIT:0:12})..."
  installer="$(mktemp)"
  curl -fsSL "https://raw.githubusercontent.com/Homebrew/install/${BREW_INSTALL_COMMIT}/install.sh" -o "$installer"
  echo "${BREW_INSTALL_SHA256}  ${installer}" | shasum -a 256 -c - || {
    echo "ERROR: Homebrew installer checksum mismatch — aborting." >&2
    rm -f "$installer"; exit 1
  }
  NONINTERACTIVE=1 bash "$installer"
  rm -f "$installer"
  brew_env
fi

# Homebrew 6+ refuses to load formulae from third-party taps until trusted.
# Trust every tap declared in the Brewfile so `brew bundle` runs non-interactively.
if brew trust --help >/dev/null 2>&1; then
  info "Trusting third-party taps declared in Brewfile..."
  grep -E '^[[:space:]]*tap[[:space:]]' "$DOTFILES/Brewfile" |
    sed -E 's/^[[:space:]]*tap[[:space:]]+"([^"]+)".*/\1/' |
    while read -r t; do brew trust --tap "$t"; done
fi

info "Installing packages from Brewfile..."
brew bundle --file="$DOTFILES/Brewfile"

# TF_PLUGIN_CACHE_DIR (zshenv) must exist; Terraform won't create it
mkdir -p "$HOME/.terraform.d/plugin-cache"

# ---------------------------------------------------------------- zsh plugins
# Prompt + plugins live in ~/.zsh — no framework. Clone each (or fast-forward
# if already present). ~/.zshrc sources them by path.
info "Installing zsh prompt + plugins into ~/.zsh..."
mkdir -p "$HOME/.zsh"
clone_or_update() {
  local url="$1" dst="$HOME/.zsh/$2"
  if [ -d "$dst/.git" ]; then
    git -C "$dst" pull --ff-only --quiet || true
  else
    git clone --depth=1 "$url" "$dst"
  fi
}
clone_or_update https://github.com/romkatv/powerlevel10k.git powerlevel10k
clone_or_update https://github.com/zsh-users/zsh-autosuggestions.git zsh-autosuggestions
clone_or_update https://github.com/zsh-users/zsh-syntax-highlighting.git zsh-syntax-highlighting

# ------------------------------------------------------------------------ nvm
# Official installer (the brew formula does not manage ~/.nvm).
if [ ! -d "$HOME/.nvm" ]; then
  info "Installing nvm..."
  PROFILE=/dev/null bash -c \
    "$(curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh)"
fi

# ---------------------------------------------------------------- Claude Code
# Native installer: puts claude in ~/.local/bin (on PATH via zprofile) and auto-updates.
if [ ! -x "$HOME/.local/bin/claude" ]; then
  info "Installing Claude Code..."
  curl -fsSL https://claude.ai/install.sh | bash
fi

# ------------------------------------------------------------------- symlinks
# link <repo-relative source> <absolute destination>
link() {
  local src="$DOTFILES/$1" dst="$2"
  [ -e "$src" ] || {
    info "skip $1 (not in repo)"; return 0
  }
  mkdir -p "$(dirname "$dst")"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then return 0; fi
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    [ -e "${dst}.backup" ] || mv "$dst" "${dst}.backup"
  fi
  ln -sfn "$src" "$dst"
  info "linked $dst -> $1"
}

# seed <repo-relative source> <absolute destination> — copy once, never overwrite.
# Used for files the owning app rewrites at runtime (symlinking would leak
# machine-local mutations back into the repo).
seed() {
  local src="$DOTFILES/$1" dst="$2"
  [ -e "$src" ] || return 0
  [ -e "$dst" ] && return 0
  mkdir -p "$(dirname "$dst")"
  cp "$src" "$dst"
  info "seeded $dst from $1"
}

info "Linking dotfiles..."
link zsh/zshrc "$HOME/.zshrc"
link zsh/zshenv "$HOME/.zshenv"
link zsh/zprofile "$HOME/.zprofile"
link zsh/p10k.zsh "$HOME/.p10k.zsh"
link git/gitconfig "$HOME/.gitconfig"
link git/gitignore_global "$HOME/.gitignore_global"
link config/gh/config.yml "$HOME/.config/gh/config.yml"
link config/htop/htoprc "$HOME/.config/htop/htoprc"
link config/neofetch/config.conf "$HOME/.config/neofetch/config.conf"

# Claude Code files are seeded, not linked: the app rewrites settings.json at
# runtime, and machine-local additions must not flow back into the repo.
seed claude/CLAUDE.md "$HOME/.claude/CLAUDE.md"
seed claude/settings.json "$HOME/.claude/settings.json"
seed claude/statusline-command.sh "$HOME/.claude/statusline-command.sh"
seed claude/keybindings.json "$HOME/.claude/keybindings.json" # self-guarded: no-op while the file is untracked

# ----------------------------------------------------------------- macOS only
if [ "$IS_MAC" = 1 ]; then
  if [ -e "$DOTFILES/iterm2/profiles.json" ]; then
    link iterm2/profiles.json \
      "$HOME/Library/Application Support/iTerm2/DynamicProfiles/profiles.json"
  fi
  info "Applying macOS defaults..."
  bash "$DOTFILES/macos/defaults.sh"
fi

# ----------------------------------------------------------- runtime defaults
if command -v pyenv >/dev/null 2>&1; then
  # Prefix match: any installed 3.11.x satisfies the default.
  # Not `grep -q`: its early exit SIGPIPEs pyenv, and pipefail turns a match into a failure.
  pyenv versions --bare | grep '^3\.11\.' >/dev/null || {
    info "Installing Python 3.11 via pyenv..."
    pyenv install -s 3.11
  }
  pyenv global 3.11 # modern pyenv resolves the prefix to the latest installed 3.11.x
fi
if [ -s "$HOME/.nvm/nvm.sh" ]; then
  # nvm is a shell function — must be sourced before use in a script
  set +u
  # shellcheck source=/dev/null # nvm.sh is installed at runtime, outside the repo
  . "$HOME/.nvm/nvm.sh"
  nvm version v24.16.0 >/dev/null 2>&1 || {
    info "Installing Node v24.16.0 via nvm..."
    nvm install v24.16.0
  }
  nvm alias default v24.16.0
  set -u
fi

info "Done. Create your machine-local files as needed (see README):"
info "  ~/.zshrc.local ~/.zshenv.local ~/.zprofile.local ~/.gitconfig.local ~/.zsh_aliases"
