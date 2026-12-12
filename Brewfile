# Brewfile — restore with `brew bundle`
# Cross-platform formulae install on macOS and Linux (Homebrew/Linuxbrew).
# macOS-only entries are gated below. VS Code extensions are intentionally
# not tracked here — VS Code Settings Sync owns them.

tap "hashicorp/tap"
tap "launchdarkly/tap"
tap "snyk/tap"

brew "bat"          # `cat` replacement (aliased in ~/.zsh_aliases)
brew "ctop"
brew "direnv"
brew "eza"          # `ls` replacement (aliased in ~/.zsh_aliases)
brew "fzf"          # fuzzy finder — sourced by ~/.zshrc (Ctrl-R / Ctrl-T / Alt-C)
brew "gh"
brew "git"
brew "git-gui"
brew "gnupg"
brew "htop"
brew "jq"
brew "ldcli"        # LaunchDarkly CLI
brew "mtr"
brew "fastfetch"  # neofetch successor (neofetch archived upstream, formula removed)
brew "pkgconf"
brew "poppler"
brew "prek"         # pre-commit drop-in (Rust)
brew "libpq"  # postgres client tools only (psql, pg_dump); no server
brew "pyenv"
brew "pyenv-virtualenv"
brew "tcl-tk@8"     # pyenv-built Pythons link tkinter against it
brew "tfenv"
brew "zoxide"       # smart `cd` (`z`) — sourced by ~/.zshrc
brew "snyk/tap/snyk"

# nvm is deliberately absent: it installs via the official installer in
# bootstrap.sh (matches the existing ~/.nvm layout; the brew formula does
# not manage ~/.nvm).

if OS.mac?
  brew "pinentry-mac"
  brew "swiftlint"                              # builds from source: needs full Xcode.app, not just Command Line Tools
  cask "1password-cli"                          # `op` — 1Password CLI
  cask "font-meslo-for-powerline"               # powerline glyph font for the iTerm2 Cobalt2 profile / Powerlevel10k prompt
end

cargo "cargo-watch"

npm "@google/gemini-cli"
npm "@shopify/cli"
npm "corepack"  # provides the pnpm/yarn shims — do not also `npm "pnpm"` (EEXIST conflict)
