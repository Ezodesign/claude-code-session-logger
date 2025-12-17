#!/bin/bash
#
# Claude Code Session Logger - Installation Script
#
# Installs the session logging hooks and configures Claude Code settings.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_DIR="$HOME/.claude"
HOOKS_DIR="$CLAUDE_DIR/hooks"
LOGS_DIR="$CLAUDE_DIR/session-logs"
SETTINGS_FILE="$CLAUDE_DIR/settings.json"

echo "Claude Code Session Logger - Installation"
echo "=========================================="
echo ""

# Check for jq dependency
if ! command -v jq &> /dev/null; then
    echo "ERROR: jq is required but not installed."
    echo "Install with: brew install jq (macOS) or apt install jq (Linux)"
    exit 1
fi

# Create directories
echo "Creating directories..."
mkdir -p "$HOOKS_DIR"
mkdir -p "$LOGS_DIR"

# Copy hook scripts
echo "Installing hook scripts..."
cp "$SCRIPT_DIR/hooks/session-logger.sh" "$HOOKS_DIR/"
cp "$SCRIPT_DIR/hooks/export-session-to-obsidian.sh" "$HOOKS_DIR/"
chmod +x "$HOOKS_DIR/session-logger.sh"
chmod +x "$HOOKS_DIR/export-session-to-obsidian.sh"

# Merge settings
echo "Configuring hooks..."
if [ -f "$SETTINGS_FILE" ]; then
    # Backup existing settings
    cp "$SETTINGS_FILE" "$SETTINGS_FILE.backup.$(date +%Y%m%d%H%M%S)"
    echo "  Backed up existing settings.json"

    # Check if hooks already exist
    if jq -e '.hooks' "$SETTINGS_FILE" > /dev/null 2>&1; then
        echo "  WARNING: Existing hooks found in settings.json"
        echo "  Merging new hooks with existing configuration..."

        # Merge hooks
        jq -s '.[0] * .[1]' "$SETTINGS_FILE" "$SCRIPT_DIR/settings.json" > "$SETTINGS_FILE.tmp"
        mv "$SETTINGS_FILE.tmp" "$SETTINGS_FILE"
    else
        # No existing hooks, just add them
        jq -s '.[0] * .[1]' "$SETTINGS_FILE" "$SCRIPT_DIR/settings.json" > "$SETTINGS_FILE.tmp"
        mv "$SETTINGS_FILE.tmp" "$SETTINGS_FILE"
    fi
else
    # No existing settings, copy ours
    cp "$SCRIPT_DIR/settings.json" "$SETTINGS_FILE"
fi

# Check for gdate (optional)
echo ""
if command -v gdate &> /dev/null; then
    echo "✓ gdate found - timestamps will have millisecond precision"
else
    echo "⚠ gdate not found - timestamps will use second precision"
    echo "  For millisecond precision: brew install coreutils (macOS)"
fi

echo ""
echo "Installation complete!"
echo ""
echo "Files installed:"
echo "  $HOOKS_DIR/session-logger.sh"
echo "  $HOOKS_DIR/export-session-to-obsidian.sh"
echo "  $SETTINGS_FILE (hooks configured)"
echo ""
echo "Log files will be stored in:"
echo "  $LOGS_DIR/"
echo ""
echo "IMPORTANT: Restart Claude Code for hooks to take effect."
echo ""
echo "Usage:"
echo "  View current session:  cat ~/.claude/session-logs/current.jsonl"
echo "  Export to Obsidian:    ~/.claude/hooks/export-session-to-obsidian.sh <session-id> <vault-path> <project>"
