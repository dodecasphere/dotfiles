#!/usr/bin/env bash

#
# Install Brew Formulae — the OS-agnostic core, shared by macOS and Linux.
# macOS-only formulae live in provisioning/mac/formulae.sh, which sources this.
# Relies on the `formula` install guard from provisioning/shared/helpers.sh.
#

doing "Installing brew applications..."

formula "bash"                    # up-to-date bash (macOS ships an ancient 3.2)
formula "bash-completion@2"       # tab completion for bash
formula "zsh-completions"         # extra tab completions for zsh
formula "zsh-autosuggestions"     # inline command suggestions from history
formula "zsh-syntax-highlighting" # colorizes commands as you type
brew tap olets/tap
brew trust --tap olets/tap        # Homebrew 6+ refuses to load non-official-tap formulae until trusted
formula "zsh-abbr"                 # inline-expanding command abbreviations (clo -> claude --model opus, etc.)
formula "ffmpeg"                  # audio/video converter
formula "fzf"                     # fuzzy finder (Ctrl-R history search, etc.)
formula "gifsicle"                # GIF optimizer/editor
formula "git"                     # up-to-date git (newer than the OS's)
formula "gh"                      # GitHub CLI (PRs, issues, API)
formula "httpie"                  # friendlier curl for HTTP requests
formula "jpegoptim"               # JPEG optimizer
formula "jq"                      # JSON processor (pretty-print with jq .)
formula "libavif"                 # AVIF image encoding/decoding
formula "node"                    # Node.js runtime
formula "optipng"                 # PNG optimizer (lossless)
formula "php-cs-fixer"            # PHP code style fixer
formula "pngquant"                # PNG compressor (lossy)
formula "python"                  # Python 3
formula "speedtest-cli"           # internet speed test
formula "svgo"                    # SVG optimizer
formula "tree"                    # directory listing as a tree
formula "wget"                    # file downloader

# Modern CLI tools
formula "eza"        # modern ls
formula "bat"        # modern cat (syntax highlighting)
formula "glow"       # renders Markdown in the terminal (tables, headings)
formula "gemini-cli" # Google's Gemini agent CLI (a second drafter for synthetic test sets)
formula "fd"         # modern find
formula "ripgrep"    # modern grep (rg)
formula "neovim"     # code viewer inside herdr panes (config/nvim, LazyVim)
formula "zoxide"     # smarter cd (replaces z)
formula "btop"       # system/process monitor
formula "tealdeer"   # tldr cheatsheets
formula "gitleaks"   # secret scanner (used by the pre-commit hook)
formula "tmux"       # terminal multiplexer
formula "herdr"      # agent multiplexer (no Linux bottle: builds from source via rust+zig)
formula "go"         # herdr builds its plugins (auto-title) from source with go

# herdr auto-title plugin: names tabs after their work (dir, branch, agent task).
# Takes effect on the next herdr server start, or now via
# `herdr plugin action invoke herdr.auto-title.restart`.
export GOPATH="$HOME/.local/share/go"  # provision.sh does not source exports; keep go out of ~/go
if ! herdr plugin list 2>/dev/null | grep -q 'herdr.auto-title'; then
  doing "herdr auto-title plugin..."
  herdr plugin install --yes kryptamine/herdr-auto-title
fi

# herdr-core (hc): the session server the Herdr desktop app (herdr-app cask)
# needs. Not in Homebrew, so use its own installer (reviewed 2026-11-09:
# writes only ~/.local/bin, no sudo, sha256 + Apple codesign checked).
# Install-only guard; re-run the installer by hand to update (keeps terminals alive).
if [ ! -x "$HOME/.local/bin/herdr-core" ]; then
  doing "herdr-core..."
  curl -fsSL https://releases.herdr.dev/core/install.sh | sh
fi

# Herdr agent skills (herdr --skill, hc --skill), rendered from the installed
# binaries. autoupdate.sh re-runs this nightly so they track upgrades.
source provisioning/shared/agent-skills.sh

# Docker helpers (the docker engine itself is per-OS: Docker Desktop cask on
# macOS, docker-ce via apt on Linux — these are just ergonomics on top).
formula "lazydocker"
formula "dive"
formula "ctop"
formula "act"
formula "mkcert"

# Install fzf key bindings + completion non-interactively, without editing rc
# files (our zshrc/bashrc already source ~/.fzf.zsh / ~/.fzf.bash).
"$(brew --prefix)/opt/fzf/install" --key-bindings --completion --no-update-rc
