#!/usr/bin/env bash
# Bootstrap this config repo onto a machine. Idempotent; existing files are backed up.
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
BACKUP_DIR="$STATE_HOME/general_config/backups/$(date +%Y%m%d-%H%M%S)"
MADE_BACKUP=0
INSTALL_BREW=1
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./install.sh [--no-brew] [--dry-run]

Sets up:
  - XDG config links: agents, atuin, cf-include, clangd, gh, ghostty, git, herdr, jj, nvim, starship, wezterm
  - AeroSpace config via ~/.aerospace.toml
  - zsh ZDOTDIR bootstrap via ~/.zshenv
  - shared agent config for Codex and OMP
  - Atuin AI permission file
  - Homebrew CLI and app dependencies on macOS unless --no-brew is passed
  - Cursor extensions, theme, skills, formatters, Vim mappings, and terminal font when Cursor is installed

Existing non-matching files are moved to ~/.local/state/general_config/backups/<timestamp>/.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-brew) INSTALL_BREW=0 ;;
    --dry-run) DRY_RUN=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage; exit 2 ;;
  esac
  shift
done

log() { printf '==> %s\n' "$*"; }
run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run]'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

real_path() {
  python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$1" 2>/dev/null || printf '%s\n' "$1"
}

backup_target() {
  local target="$1" rel backup
  rel="${target#$HOME/}"
  [[ "$rel" == "$target" ]] && rel="${target#/}"
  backup="$BACKUP_DIR/$rel"
  if [[ "$MADE_BACKUP" -eq 0 ]]; then
    run mkdir -p "$BACKUP_DIR"
    MADE_BACKUP=1
  fi
  run mkdir -p "$(dirname "$backup")"
  if [[ -e "$backup" || -L "$backup" ]]; then
    backup="$backup.$RANDOM"
  fi
  log "Backing up $target -> $backup"
  run mv "$target" "$backup"
}

link_path() {
  local source="$1" target="$2"

  if [[ ! -e "$source" && ! -L "$source" ]]; then
    log "Missing source, skipping: $source"
    return 0
  fi

  if [[ "$source" == "$target" ]]; then
    log "Present: $target"
    return 0
  fi

  if [[ -e "$target" || -L "$target" ]]; then
    if [[ "$(real_path "$source")" == "$(real_path "$target")" ]]; then
      log "Linked: $target"
      return 0
    fi
    backup_target "$target"
  fi

  run mkdir -p "$(dirname "$target")"
  log "Linking $target -> $source"
  run ln -s "$source" "$target"
}

ensure_line() {
  local file="$1" line="$2"
  run mkdir -p "$(dirname "$file")"
  if [[ ! -f "$file" ]] || ! grep -qxF "$line" "$file" 2>/dev/null; then
    log "Adding line to $file: $line"
    if [[ "$DRY_RUN" -eq 1 ]]; then
      printf '[dry-run] append %q to %q\n' "$line" "$file"
    else
      printf '%s\n' "$line" >> "$file"
    fi
  fi
}

install_brew_packages() {
  [[ "$INSTALL_BREW" -eq 1 ]] || return 0
  if [[ "$(uname -s)" != "Darwin" ]]; then
    log "Non-macOS host; skipping Homebrew packages"
    return 0
  fi

  if ! command -v brew >/dev/null 2>&1; then
    log "Installing Homebrew"
    if [[ "$DRY_RUN" -eq 1 ]]; then
      printf '[dry-run] install Homebrew\n'
      return 0
    fi
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi

  if [[ -x /opt/homebrew/bin/brew ]]; then
    # shellcheck disable=SC2046
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    # shellcheck disable=SC2046
    eval "$(/usr/local/bin/brew shellenv)"
  fi

  local formulae=(
    git
    gh
    jj
    can1357/tap/omp
    herdr
    neovim
    starship
    zoxide
    fzf
    atuin
    age
    eza
    bat
    fd
    ripgrep
    jq
    tree
    clang-format
    llvm
    rust-analyzer
    lua-language-server
    pyright
    stylua
    ruff
    tectonic
    lazygit
  )

  log "Installing Homebrew formulae"
  local pkg
  for pkg in "${formulae[@]}"; do
    if ! brew list --formula "$pkg" >/dev/null 2>&1; then
      run brew install "$pkg"
    fi
  done

  local casks=(
    nikitabobko/tap/aerospace
    ghostty
    skim
  )

  log "Installing Homebrew casks"
  for pkg in "${casks[@]}"; do
    if ! brew list --cask "$pkg" >/dev/null 2>&1; then
      run brew install --cask "$pkg"
    fi
  done
}

find_cursor_cli() {
  if command -v cursor >/dev/null 2>&1; then
    command -v cursor
    return 0
  fi
  if [[ "$(uname -s)" == "Darwin" ]] && [[ -x /Applications/Cursor.app/Contents/Resources/app/bin/cursor ]]; then
    printf '%s\n' /Applications/Cursor.app/Contents/Resources/app/bin/cursor
    return 0
  fi
  return 1
}

install_cursor() {
  local cursor_cli
  if ! cursor_cli="$(find_cursor_cli)"; then
    log "Cursor is not installed; skipping Cursor customization"
    return 0
  fi

  log "Configuring Cursor"
  if [[ "$INSTALL_BREW" -eq 1 ]] && [[ "$(uname -s)" == "Darwin" ]] && command -v brew >/dev/null 2>&1; then
    if ! brew list --cask font-jetbrains-mono-nerd-font >/dev/null 2>&1; then
      run brew install --cask font-jetbrains-mono-nerd-font
    fi
  fi

  local args=(
    python3
    "$REPO_DIR/cursor/install.py"
    --cursor-cli "$cursor_cli"
    --backup-dir "$BACKUP_DIR"
  )
  if [[ "$DRY_RUN" -eq 1 ]]; then
    args+=(--dry-run)
  fi
  "${args[@]}"
  if [[ -d "$BACKUP_DIR" ]]; then
    MADE_BACKUP=1
  fi
}

install_zinit() {
  local zinit_home="${XDG_DATA_HOME:-$HOME/.local/share}/zinit/zinit.git"
  if [[ ! -d "$zinit_home" ]]; then
    log "Installing zinit"
    run mkdir -p "$(dirname "$zinit_home")"
    run git clone https://github.com/zdharma-continuum/zinit.git "$zinit_home"
  fi
}

install_wezterm_resurrection() {
  local data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
  local plugin_dir="$data_home/wezterm/resurrect.wezterm"
  local identity="$CONFIG_HOME/wezterm/resurrect.agekey"
  local plugin_commit="a6ef58bdf3946f5c3b6e0a191b32ec1cdb97cef9"

  if [[ ! -d "$plugin_dir/.git" ]]; then
    log "Installing pinned WezTerm resurrection plugin"
    run mkdir -p "$(dirname "$plugin_dir")"
    run git clone https://github.com/xRyul/resurrect.wezterm.git "$plugin_dir"
    run git -C "$plugin_dir" checkout "$plugin_commit"
  fi

  if [[ ! -f "$identity" ]]; then
    if ! command -v age-keygen >/dev/null 2>&1; then
      log "age-keygen is unavailable; skipping WezTerm resurrection identity"
      return 0
    fi
    log "Generating WezTerm resurrection identity"
    run mkdir -p "$(dirname "$identity")"
    run age-keygen -o "$identity"
    run chmod 600 "$identity"
  fi
}

install_config_links() {
  log "Linking XDG config"
  run mkdir -p "$CONFIG_HOME"

  local item
  for item in agents atuin cf-include clangd gh ghostty git herdr jj nvim starship.toml wezterm; do
    link_path "$REPO_DIR/$item" "$CONFIG_HOME/$item"
  done

  log "Linking AeroSpace config"
  link_path "$REPO_DIR/aerospace/aerospace.toml" "$HOME/.aerospace.toml"

  log "Bootstrapping zsh"
  link_path "$REPO_DIR/zsh" "$CONFIG_HOME/zsh"
  ensure_line "$HOME/.zshenv" 'export ZDOTDIR="$HOME/.config/zsh"'
  ensure_line "$HOME/.zshenv" '[[ -f "$ZDOTDIR/.zshenv" ]] && source "$ZDOTDIR/.zshenv"'

  log "Linking Git compatibility files"
  link_path "$CONFIG_HOME/git/config" "$HOME/.gitconfig"
  link_path "$CONFIG_HOME/git/ignore" "$HOME/.gitignore_global"
  if [[ "$(uname -s)" == "Darwin" ]]; then
    # clangd ignores XDG_CONFIG_HOME on macOS
    link_path "$CONFIG_HOME/clangd/config.yaml" "$HOME/Library/Preferences/clangd/config.yaml"
  fi

  log "Linking shared agent config"
  run mkdir -p "$HOME/.codex" "$HOME/.omp/agent"
  link_path "$CONFIG_HOME/agents/AGENTS.md" "$HOME/.codex/AGENTS.md"
  link_path "$CONFIG_HOME/agents/AGENTS.md" "$HOME/.omp/agent/AGENTS.md"
  link_path "$CONFIG_HOME/agents/skills" "$HOME/.codex/skills"
  link_path "$CONFIG_HOME/agents/skills" "$HOME/.omp/agent/skills"

  log "Linking Atuin AI permissions"
  run mkdir -p "$HOME/.atuin"
  link_path "$REPO_DIR/.atuin/permissions.ai.toml" "$HOME/.atuin/permissions.ai.toml"
}

install_config_links
install_brew_packages
install_wezterm_resurrection
install_cursor
install_zinit

log "Done. Restart your terminal or run: exec zsh"
if [[ "$MADE_BACKUP" -eq 1 ]]; then
  log "Backups: $BACKUP_DIR"
fi
