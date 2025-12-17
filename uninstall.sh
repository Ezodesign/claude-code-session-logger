#!/bin/bash
#
# Claude Code Session Logger - Uninstallation Script
#
# Removes the session logging hooks. Preserves log files.
#

set -euo pipefail

CLAUDE_DIR="$HOME/.claude"
HOOKS_DIR="$CLAUDE_DIR/hooks"
SETTINGS_FILE="$CLAUDE_DIR/settings.json"

echo "Claude Code Session Logger - Uninstallation"
echo "============================================"
echo ""

# Remove hook scripts
echo "Removing hook scripts..."
rm -f "$HOOKS_DIR/session-logger.sh"
rm -f "$HOOKS_DIR/export-session-to-obsidian.sh"

# Remove hooks from settings
if [ -f "$SETTINGS_FILE" ]; then
    echo "Removing hooks from settings.json..."

    # Backup settings
    cp "$SETTINGS_FILE" "$SETTINGS_FILE.backup.$(date +%Y%m%d%H%M%S)"

    # Remove our specific hooks (keep other hooks if any)
    jq 'del(.hooks.SessionStart, .hooks.UserPromptSubmit, .hooks.PreToolUse, .hooks.PostToolUse, .hooks.Stop)' \
        "$SETTINGS_FILE" > "$SETTINGS_FILE.tmp"

    # If hooks is now empty, remove it entirely
    if jq -e '.hooks == {}' "$SETTINGS_FILE.tmp" > /dev/null 2>&1; then
        jq 'del(.hooks)' "$SETTINGS_FILE.tmp" > "$SETTINGS_FILE.tmp2"
        mv "$SETTINGS_FILE.tmp2" "$SETTINGS_FILE"
        rm -f "$SETTINGS_FILE.tmp"
    else
        mv "$SETTINGS_FILE.tmp" "$SETTINGS_FILE"
    fi
fi

echo ""
echo "Uninstallation complete!"
echo ""
echo "Note: Log files in ~/.claude/session-logs/ were preserved."
echo "To remove them: rm -rf ~/.claude/session-logs/"
echo ""
echo "Restart Claude Code for changes to take effect."
