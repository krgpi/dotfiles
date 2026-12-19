#!/bin/bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

export PATH="$HOME/.local/bin:$PATH"

if ! command -v claude &>/dev/null; then
    echo "Installing Claude Code"
    curl -fsSL https://claude.ai/install.sh | bash
fi

if claude plugin marketplace list | grep -q "karaage-dotfiles"; then
    echo "Claude Code marketplace karaage-dotfiles is already added"
else
    echo "Adding Claude Code marketplace"
    claude plugin marketplace add "$DOTFILES_DIR/claude-marketplace"
fi

# マーケットプレイスは settings.json の extraKnownMarketplaces で ref を固定しているため、--marketplace で追加し直さない
if claude plugin list | grep -q "merman@merman"; then
    echo "Claude Code plugin merman is already installed"
else
    echo "Installing Claude Code plugin merman"
    claude plugin install merman@merman
fi
