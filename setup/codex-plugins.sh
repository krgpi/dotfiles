#!/bin/bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v codex &>/dev/null; then
    echo "Codex is not installed, skipping"
    exit 0
fi

if codex plugin marketplace list | grep -q "karaage-dotfiles"; then
    echo "Codex marketplace karaage-dotfiles is already added"
else
    echo "Adding Codex marketplace"
    codex plugin marketplace add "$DOTFILES_DIR/claude-marketplace"
fi

if codex plugin list | grep -q "karaage-tools@karaage-dotfiles  *installed"; then
    echo "Codex plugin karaage-tools is already installed"
else
    echo "Installing Codex plugin karaage-tools"
    codex plugin add karaage-tools@karaage-dotfiles
fi

if codex mcp get karaage-statusline &>/dev/null; then
    echo "Codex statusline provider is already added"
else
    echo "Adding Codex statusline provider"
    codex mcp add karaage-statusline -- python3 -u "$DOTFILES_DIR/codex/statusline.py"
fi

codex features enable tui_extensions_statusline
