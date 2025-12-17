#!/bin/bash
#
# Export Claude Code Session Log to Obsidian
#
# Converts a JSONL session log into an Obsidian-compatible markdown file
# with proper frontmatter for Dataview queries.
#
# Usage: export-session-to-obsidian.sh <session-id> <vault-path> <project-name>
#
# Example:
#   export-session-to-obsidian.sh abc123 \
#     "/Users/jsp/Library/Mobile Documents/iCloud~md~obsidian/Documents/Greenleaf Advancement" \
#     "CiviCRM YooTheme Integration"
#

set -euo pipefail

SESSION_ID="${1:-}"
VAULT_PATH="${2:-}"
PROJECT_NAME="${3:-Unknown Project}"

if [ -z "$SESSION_ID" ] || [ -z "$VAULT_PATH" ]; then
    echo "Usage: export-session-to-obsidian.sh <session-id> <vault-path> <project-name>"
    exit 1
fi

LOG_DIR="$HOME/.claude/session-logs"
LOG_FILE="$LOG_DIR/${SESSION_ID}.jsonl"

if [ ! -f "$LOG_FILE" ]; then
    echo "Error: Session log not found: $LOG_FILE"
    exit 1
fi

# Extract session metadata
FIRST_ENTRY=$(head -1 "$LOG_FILE")
LAST_ENTRY=$(tail -1 "$LOG_FILE")

SESSION_START=$(echo "$FIRST_ENTRY" | jq -r '.timestamp')
SESSION_END=$(echo "$LAST_ENTRY" | jq -r '.timestamp')
SESSION_DATE=$(echo "$SESSION_START" | cut -d'T' -f1)
CWD=$(jq -r 'select(.event == "session-start") | .cwd' "$LOG_FILE" | head -1)

# Calculate duration
START_EPOCH=$(date -j -f "%Y-%m-%dT%H:%M:%S" "${SESSION_START%.*}" "+%s" 2>/dev/null || echo "0")
END_EPOCH=$(date -j -f "%Y-%m-%dT%H:%M:%S" "${SESSION_END%.*}" "+%s" 2>/dev/null || echo "0")

if [ "$START_EPOCH" != "0" ] && [ "$END_EPOCH" != "0" ]; then
    DURATION_SECS=$((END_EPOCH - START_EPOCH))
    DURATION_MINS=$((DURATION_SECS / 60))
    if [ $DURATION_MINS -lt 60 ]; then
        DURATION="~${DURATION_MINS} min"
    else
        DURATION_HRS=$((DURATION_MINS / 60))
        DURATION="~${DURATION_HRS} hrs"
    fi
else
    DURATION="unknown"
fi

# Count events
USER_PROMPTS=$(grep -c '"event": "user-prompt"' "$LOG_FILE" || echo "0")
TOOL_CALLS=$(grep -c '"event": "pre-tool"' "$LOG_FILE" || echo "0")

# Determine session number for the day
SESSIONS_DIR="$VAULT_PATH/Projects/Sessions"
mkdir -p "$SESSIONS_DIR"

EXISTING_SESSIONS=$(ls "$SESSIONS_DIR" 2>/dev/null | grep "^${SESSION_DATE}-session-" | wc -l | tr -d ' ')
SESSION_NUM=$((EXISTING_SESSIONS + 1))

OUTPUT_FILE="$SESSIONS_DIR/${SESSION_DATE}-session-${SESSION_NUM}.md"

# Generate markdown
cat > "$OUTPUT_FILE" << EOF
---
date: $SESSION_DATE
project: $PROJECT_NAME
type: development
duration: $DURATION
session_id: $SESSION_ID
tags:
  - auto-generated
  - session-log
---

# Session: $SESSION_DATE (Session $SESSION_NUM) - Auto-generated Log

## Summary

This session log was automatically generated from Claude Code hook data.

- **Duration**: $DURATION
- **User prompts**: $USER_PROMPTS
- **Tool calls**: $TOOL_CALLS
- **Working directory**: \`$CWD\`

## Timeline

EOF

# Process each log entry
while IFS= read -r line; do
    TS=$(echo "$line" | jq -r '.timestamp')
    TIME=$(echo "$TS" | cut -d'T' -f2 | cut -d'.' -f1)
    EVENT=$(echo "$line" | jq -r '.event')

    case "$EVENT" in
        session-start)
            SOURCE=$(echo "$line" | jq -r '.source // "startup"')
            echo "### $TIME - Session Start ($SOURCE)" >> "$OUTPUT_FILE"
            echo "" >> "$OUTPUT_FILE"
            ;;
        user-prompt)
            PREVIEW=$(echo "$line" | jq -r '.prompt_preview // ""' | head -c 200)
            echo "### $TIME - User Prompt" >> "$OUTPUT_FILE"
            echo "" >> "$OUTPUT_FILE"
            echo "> $PREVIEW" >> "$OUTPUT_FILE"
            echo "" >> "$OUTPUT_FILE"
            ;;
        pre-tool)
            TOOL=$(echo "$line" | jq -r '.tool // "unknown"')
            SUMMARY=$(echo "$line" | jq -r '.summary // ""')
            echo "**$TIME** - Tool: \`$TOOL\` - $SUMMARY" >> "$OUTPUT_FILE"
            echo "" >> "$OUTPUT_FILE"
            ;;
        assistant-turn-end)
            echo "---" >> "$OUTPUT_FILE"
            echo "" >> "$OUTPUT_FILE"
            ;;
        session-end)
            REASON=$(echo "$line" | jq -r '.reason // "unknown"')
            echo "### $TIME - Session End ($REASON)" >> "$OUTPUT_FILE"
            echo "" >> "$OUTPUT_FILE"
            ;;
    esac
done < "$LOG_FILE"

# Add footer
cat >> "$OUTPUT_FILE" << EOF

---

## Notes

> This file was auto-generated from session log data. Review and edit as needed.
> Source: \`~/.claude/session-logs/${SESSION_ID}.jsonl\`

## Related Files

- [[CiviCRM-YooTheme-Integration]]
EOF

echo "Exported to: $OUTPUT_FILE"
