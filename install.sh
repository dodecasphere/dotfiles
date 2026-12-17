#!/usr/bin/env bash

clear
echo "      _       _    __ _ _             "
echo "     | |     | |  / _(_) |            "
echo "   __| | ___ | |_| |_ _| | ___  ___   "
echo "  / _\` |/ _ \| __|  _| | |/ _ \/ __|  "
echo " | (_| | (_) | |_| | | | |  __/\__ \  "
echo "(_)__,_|\___/ \__|_| |_|_|\___||___/  "
echo "______________________________________________"
echo
echo "Installing dotfiles into your home directory"
echo

backup_dir=".backup_old_dot_files"

for name in *; do

  target="$HOME/.$name"

  # ignore *.md and *.sh files, the claude/ subtree (handled separately
  # below — it links individual files into ~/.claude, not the whole dir) and
  # config/ (linked file-by-file into ~/.config below, not ~/.config itself),
  # and a stray ssh/ (~/.ssh is a real dir; keys link from the secrets repo)
  if [[ ${name: -3} != ".sh" && ${name: -3} != ".md" && "$name" != "claude" && "$name" != "config" && "$name" != "ssh" ]]; then
    # check if file already exists
    if [ -e "$target" ]; then
      # check if file is a symlink.
      # if it is symlink we just delete it
      # if it's a real file we back it up
      if [ ! -L "$target" ]; then
        # create backup dir if it's not there
        if [ ! -d "$HOME/$backup_dir" ]; then
          mkdir -p "$HOME/$backup_dir"
        fi
        echo "Backing up .$name in $HOME/$backup_dir/ directory"
        cp "$target" "$HOME/$backup_dir/.$name$(date +"%d-%m-%Y-%H:%M:%S")"
      fi
      rm -rf "$target"
    fi

    echo "Creating $target"
    ln -s "$PWD/$name" "$target"
  fi

done

# --- XDG app configs (~/.config/<app>/...) --------------------------------
# config/<app>/<path> is linked to ~/.config/<app>/<path>, one file at a time,
# never the app dir itself: ~/.config/herdr also holds sockets, logs and
# session state that must stay machine-local, and ~/.config/nvim grows
# lazy-lock.json and plugin caches. Real files in the way are backed up.
if [ -d "$PWD/config" ]; then
  find "$PWD/config" -type f | while read -r src; do
    rel="${src#"$PWD/config/"}"
    dst="$HOME/.config/$rel"
    mkdir -p "$(dirname "$dst")"
    if [ -e "$dst" ] && [ ! -L "$dst" ]; then
      mkdir -p "$HOME/$backup_dir"
      echo "Backing up .config/$rel in $HOME/$backup_dir/"
      mv "$dst" "$HOME/$backup_dir/config-$(echo "$rel" | tr / -)$(date +"%d-%m-%Y-%H:%M:%S")"
    fi
    rm -f "$dst"
    echo "Creating $dst"
    ln -s "$src" "$dst"
  done
fi

# --- glow on macOS ---------------------------------------------------------
# glow reads ~/Library/Preferences/glow on macOS and ignores ~/.config/glow
# (checked 2026-12-17, glow 3.1.0), so point it at the same config/glow file.
if [[ "$(uname)" == "Darwin" && -f "$PWD/config/glow/glow.yml" ]]; then
  glow_dst="$HOME/Library/Preferences/glow/glow.yml"
  mkdir -p "$(dirname "$glow_dst")"
  if [ -e "$glow_dst" ] && [ ! -L "$glow_dst" ]; then
    mkdir -p "$HOME/$backup_dir"
    echo "Backing up glow.yml in $HOME/$backup_dir/"
    mv "$glow_dst" "$HOME/$backup_dir/glow.yml$(date +"%d-%m-%Y-%H:%M:%S")"
  fi
  rm -f "$glow_dst"
  echo "Creating $glow_dst"
  ln -s "$PWD/config/glow/glow.yml" "$glow_dst"
fi

# --- Claude Code config (~/.claude) ---------------------------------------
# The canonical config lives in this repo's claude/ subtree. We symlink it into
# ~/.claude, which is otherwise full of machine-local state (plugins/, projects/,
# caches, credentials, session/daemon files) that must stay out of git.
# Top-level files are linked individually so that local junk is never touched;
# the config subdirectories are ours alone and linked wholesale.
claude_src="$PWD/claude"
claude_dst="$HOME/.claude"
if [ -d "$claude_src" ]; then
  mkdir -p "$claude_dst"

  link_claude() {
    # $1 = name under claude/  (file or directory)
    local src="$claude_src/$1"
    local dst="$claude_dst/$1"
    # Skills and commands now ship from the personal-skills plugin store, so
    # claude/skills and claude/commands are normally absent here. Skip a
    # missing or empty source, and clear any stale symlink left from when the
    # dir did exist, so ~/.claude never keeps a dangling link.
    if [ ! -e "$src" ] || { [ -d "$src" ] && [ -z "$(ls -A "$src" 2>/dev/null)" ]; }; then
      if [ -L "$dst" ] && readlink "$dst" | grep -qF "$claude_src/"; then
        echo "Removing stale link $dst (no longer in repo)"
        rm -f "$dst"
      fi
      return 0
    fi
    if [ -e "$dst" ] && [ ! -L "$dst" ]; then
      mkdir -p "$HOME/$backup_dir"
      echo "Backing up .claude/$1 in $HOME/$backup_dir/"
      mv "$dst" "$HOME/$backup_dir/claude-$(basename "$1")$(date +"%d-%m-%Y-%H:%M:%S")"
    fi
    rm -rf "$dst"
    echo "Creating $dst"
    ln -s "$src" "$dst"
  }

  # Individual top-level files (never link the ~/.claude dir itself).
  # NB: the old app-generated statusline-command.sh / statusline-config.txt are
  # deliberately NOT linked — the Claude Usage app overwrites those top-level
  # files in place. Our portable statusline lives in the statusline/ subdir
  # below (a path the app never touches) and settings.json points at it.
  for f in CLAUDE.md settings.json; do
    link_claude "$f"
  done
  # Config subdirectories (ours alone; safe to link wholesale). skills and
  # commands ship from the plugin store and are deliberately not linked:
  # ~/.claude/skills is a real dir where agent-skills.sh renders the Herdr skills.
  for d in agents hooks rules memory statusline; do
    link_claude "$d"
  done
fi

# --- Dotfiles project memory (~/.claude/projects/…/memory) ----------------
# project-memory/ holds project-specific Claude memories for this repo
# (moved out of the retired brain/ dir, 2026-07-17). We symlink it into the
# path Claude Code uses for this project so memories survive a machine wipe
# and stay version-controlled.
# Claude Code names a project dir after its resolved path with every
# non-alphanumeric turned into "-" (/home/u/Dotfiles -> -home-u-Dotfiles).
dotfiles_project_memory_dst="$HOME/.claude/projects/$(pwd -P | sed 's/[^A-Za-z0-9]/-/g')/memory"
dotfiles_project_memory_src="$PWD/project-memory"
if [ -d "$dotfiles_project_memory_src" ]; then
  mkdir -p "$(dirname "$dotfiles_project_memory_dst")"
  if [ -e "$dotfiles_project_memory_dst" ] && [ ! -L "$dotfiles_project_memory_dst" ]; then
    mkdir -p "$HOME/$backup_dir"
    echo "Backing up $dotfiles_project_memory_dst in $HOME/$backup_dir/"
    mv "$dotfiles_project_memory_dst" "$HOME/$backup_dir/claude-project-memory-$(date +"%d-%m-%Y-%H:%M:%S")"
  fi
  rm -rf "$dotfiles_project_memory_dst"
  echo "Creating $dotfiles_project_memory_dst"
  ln -s "$dotfiles_project_memory_src" "$dotfiles_project_memory_dst"
fi

# Activate this repo's git hooks (the gitleaks secret-scan pre-commit hook).
if [ -d "$PWD/.githooks" ] && git -C "$PWD" rev-parse --git-dir > /dev/null 2>&1; then
  echo "Enabling git hooks (core.hooksPath = .githooks)"
  chmod +x "$PWD/.githooks/"* 2>/dev/null
  git -C "$PWD" config core.hooksPath .githooks
fi

echo "Run chsh -s /bin/zsh to use zsh (or chsh -s /bin/bash for bash) — both are configured"

