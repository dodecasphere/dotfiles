#!/usr/bin/env bash

#
# `./provision.sh --mac`, `--linux` or `--forge` (a Laravel Forge server)
#

clear

# Functions
source functions

sudo -v

while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

if [[ "$1" == "--mac" ]]; then
    # Install guards (formula/cask/mas_install/... skip anything already installed)
    source provisioning/shared/helpers.sh

    source provisioning/mac/terminal.sh
    source provisioning/mac/xcode.sh

    source provisioning/mac/brew.sh
    source provisioning/mac/formulae.sh
    source provisioning/mac/apps.sh
    source provisioning/mac/tailscale.sh  # CLI daemon, not the cask; before herdr.sh, which reaches machines over the tailnet
    source provisioning/shared/agent-skills.sh  # again: herdr-app cask lands in apps.sh, after formulae.sh rendered
    source provisioning/mac/fonts.sh
    source provisioning/mac/app-store-apps.sh

    # Fix zsh compinit "insecure directories" warning — Homebrew leaves share/ group-writable.
    chmod -R go-w "$(brew --prefix)/share"

    source provisioning/mac/macos.sh

    source provisioning/shared/node.sh
    source provisioning/shared/claude.sh
    source provisioning/shared/secrets.sh
    source provisioning/mac/ssh.sh
    source provisioning/mac/herdr.sh
    source provisioning/mac/herdr-layout.sh
    source provisioning/mac/git.sh
    source provisioning/mac/php.sh

    source provisioning/mac/launchagents.sh

    source provisioning/mac/todo.sh

elif [[ "$1" == "--linux" ]]; then
    # Must run as a normal sudo user, not root: Homebrew's installer refuses
    # root, and everything downstream (brew, npm, crontabs, chsh) should
    # belong to the real user. On a fresh VPS: adduser + usermod -aG sudo,
    # ssh in as that user, then run this.
    if [ "$(id -u)" -eq 0 ]; then
        echo "Do not run provisioning as root — create a sudo user and re-run as them." >&2
        exit 1
    fi

    # Base system packages (also what Homebrew-on-Linux needs), then brew itself.
    source provisioning/linux/apt.sh
    source provisioning/linux/updates.sh
    source provisioning/linux/hardening.sh
    source provisioning/linux/tailscale.sh
    source provisioning/linux/docker.sh
    source provisioning/linux/swap.sh
    source provisioning/linux/brew.sh

    # Install guards — portable; the mac-only ones (cask/mas_install) are
    # defined but simply never called on this path.
    source provisioning/shared/helpers.sh

    source provisioning/shared/formulae.sh

    # Headless-only git TUI and its diff renderer (the Mac uses GitHub Desktop).
    formula "lazygit"
    formula "git-delta"

    # Fix zsh compinit "insecure directories" warning — same brew quirk as macOS.
    chmod -R go-w "$(brew --prefix)/share"

    source provisioning/shared/node.sh
    source provisioning/shared/claude.sh
    source provisioning/linux/codex.sh
    source provisioning/shared/secrets.sh
    source provisioning/linux/git.sh
    source provisioning/linux/php.sh

    source provisioning/linux/crons.sh

elif [[ "$1" == "--forge" ]]; then
    # Laravel Forge server: Forge owns apt, PHP, Node, composer, the firewall,
    # sshd, swap and ~/.ssh, so none of those are touched. User-space only:
    # brew CLI tools, Claude Code, Codex, crons, zsh.
    if [ "$(id -u)" -eq 0 ]; then
        echo "Do not run provisioning as root — run it as the forge user." >&2
        exit 1
    fi

    source provisioning/linux/brew.sh
    source provisioning/shared/helpers.sh
    source provisioning/forge/formulae.sh
    chmod -R go-w "$(brew --prefix)/share"

    # Global npm installs go to ~/.local instead of Forge's /usr. Set via env,
    # not `npm config set`, which would write through the ~/.npmrc symlink
    # into this repo.
    export NPM_CONFIG_PREFIX="$HOME/.local"
    grep -qs 'NPM_CONFIG_PREFIX' "$HOME/.shell.local" || \
        echo 'export NPM_CONFIG_PREFIX="$HOME/.local"' >> "$HOME/.shell.local"

    SKIP_PLAYWRIGHT=1   # claude.sh: no Playwright MCP, no Chrome
    source provisioning/shared/claude.sh
    source provisioning/linux/codex.sh

    source provisioning/forge/crons.sh

fi



# Default to zsh (macOS ships it at /bin/zsh; on Linux apt's is /usr/bin/zsh —
# resolve whichever exists). Bash remains fully configured — switch any time
# with `chsh -s /bin/bash`.
if [ "$(basename "$SHELL")" != "zsh" ]; then
    chsh -s "$(command -v zsh)"
fi
