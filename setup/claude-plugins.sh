#!/bin/bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

export PATH="$HOME/.local/bin:$PATH"

if ! command -v claude &>/dev/null; then
    echo "Installing Claude Code"
    curl -fsSL https://claude.ai/install.sh | bash
fi

for config_dir in "" "$HOME/.claude-work"; do
    label="${config_dir:-$HOME/.claude}"

    if env ${config_dir:+CLAUDE_CONFIG_DIR="$config_dir"} claude plugin marketplace list | grep -q "karaage-dotfiles"; then
        echo "Claude Code marketplace karaage-dotfiles is already added ($label)"
    else
        echo "Adding Claude Code marketplace ($label)"
        env ${config_dir:+CLAUDE_CONFIG_DIR="$config_dir"} claude plugin marketplace add "$DOTFILES_DIR/claude-marketplace"
    fi

    # マーケットプレイスは settings.json の extraKnownMarketplaces で ref を固定しているため、--marketplace で追加し直さない
    if env ${config_dir:+CLAUDE_CONFIG_DIR="$config_dir"} claude plugin list | grep -q "merman@merman"; then
        echo "Claude Code plugin merman is already installed ($label)"
    else
        echo "Installing Claude Code plugin merman ($label)"
        env ${config_dir:+CLAUDE_CONFIG_DIR="$config_dir"} claude plugin install merman@merman
    fi
done
