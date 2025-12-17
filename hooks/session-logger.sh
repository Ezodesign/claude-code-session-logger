#!/bin/bash
#
# Claude Code Session Logger
#
# Streams timestamped conversation events to a JSONL log file for
# accurate session reconstruction after context overflow.
#
# Usage: session-logger.sh <event-type>
# Events: session-start, user-prompt, assistant-response, pre-tool, post-tool, session-end
#
# Log files are stored in ~/.claude/session-logs/<session-id>.jsonl
# A symlink ~/.claude/session-logs/current.jsonl points to the active session
#

set -euo pipefail

EVENT_TYPE="${1:-unknown}"
LOG_DIR="$HOME/.claude/session-logs"
# macOS date doesn't support %N for nanoseconds, use gdate if available or fallback
if command -v gdate &> /dev/null; then
    TIMESTAMP=$(gdate -u '+%Y-%m-%dT%H:%M:%S.%3NZ')
else
    TIMESTAMP=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
fi

# Read JSON from stdin
HOOK_DATA=$(cat)

# Extract session ID
SESSION_ID=$(echo "$HOOK_DATA" | jq -r '.session_id // "unknown"')

# Ensure log directory exists
mkdir -p "$LOG_DIR"

# Define log file path
LOG_FILE="$LOG_DIR/${SESSION_ID}.jsonl"

# Extract relevant data based on event type
case "$EVENT_TYPE" in
    session-start)
        SOURCE=$(echo "$HOOK_DATA" | jq -r '.source // "unknown"')
        CWD=$(echo "$HOOK_DATA" | jq -r '.cwd // "unknown"')

        # Create/update symlink to current session
        ln -sf "$LOG_FILE" "$LOG_DIR/current.jsonl"

        LOG_ENTRY=$(jq -n \
            --arg ts "$TIMESTAMP" \
            --arg event "$EVENT_TYPE" \
            --arg session "$SESSION_ID" \
            --arg source "$SOURCE" \
            --arg cwd "$CWD" \
            '{timestamp: $ts, event: $event, session_id: $session, source: $source, cwd: $cwd}')
        ;;

    user-prompt)
        PROMPT=$(echo "$HOOK_DATA" | jq -r '.prompt // ""')
        # Truncate very long prompts for the log (keep full in transcript)
        PROMPT_PREVIEW=$(echo "$PROMPT" | head -c 500)
        if [ ${#PROMPT} -gt 500 ]; then
            PROMPT_PREVIEW="${PROMPT_PREVIEW}... [truncated, ${#PROMPT} chars total]"
        fi

        LOG_ENTRY=$(jq -n \
            --arg ts "$TIMESTAMP" \
            --arg event "$EVENT_TYPE" \
            --arg session "$SESSION_ID" \
            --arg prompt "$PROMPT_PREVIEW" \
            '{timestamp: $ts, event: $event, session_id: $session, prompt_preview: $prompt}')
        ;;

    pre-tool)
        TOOL_NAME=$(echo "$HOOK_DATA" | jq -r '.tool_name // "unknown"')
        TOOL_USE_ID=$(echo "$HOOK_DATA" | jq -r '.tool_use_id // "unknown"')

        # Extract summary info based on tool type
        case "$TOOL_NAME" in
            Read)
                TOOL_SUMMARY=$(echo "$HOOK_DATA" | jq -r '.tool_input.file_path // "unknown"')
                ;;
            Write)
                TOOL_SUMMARY=$(echo "$HOOK_DATA" | jq -r '.tool_input.file_path // "unknown"')
                ;;
            Edit)
                TOOL_SUMMARY=$(echo "$HOOK_DATA" | jq -r '.tool_input.file_path // "unknown"')
                ;;
            Bash)
                CMD=$(echo "$HOOK_DATA" | jq -r '.tool_input.command // ""')
                TOOL_SUMMARY=$(echo "$CMD" | head -c 100)
                ;;
            Glob|Grep)
                TOOL_SUMMARY=$(echo "$HOOK_DATA" | jq -r '.tool_input.pattern // "unknown"')
                ;;
            Task)
                TOOL_SUMMARY=$(echo "$HOOK_DATA" | jq -r '.tool_input.description // "unknown"')
                ;;
            *)
                TOOL_SUMMARY=$(echo "$HOOK_DATA" | jq -c '.tool_input' | head -c 100)
                ;;
        esac

        LOG_ENTRY=$(jq -n \
            --arg ts "$TIMESTAMP" \
            --arg event "$EVENT_TYPE" \
            --arg session "$SESSION_ID" \
            --arg tool "$TOOL_NAME" \
            --arg tool_id "$TOOL_USE_ID" \
            --arg summary "$TOOL_SUMMARY" \
            '{timestamp: $ts, event: $event, session_id: $session, tool: $tool, tool_use_id: $tool_id, summary: $summary}')
        ;;

    post-tool)
        TOOL_NAME=$(echo "$HOOK_DATA" | jq -r '.tool_name // "unknown"')
        TOOL_USE_ID=$(echo "$HOOK_DATA" | jq -r '.tool_use_id // "unknown"')

        # Check if tool succeeded (basic heuristic)
        RESPONSE=$(echo "$HOOK_DATA" | jq -r '.tool_response // ""')
        if echo "$RESPONSE" | grep -qi "error\|failed\|exception"; then
            STATUS="error"
        else
            STATUS="success"
        fi

        LOG_ENTRY=$(jq -n \
            --arg ts "$TIMESTAMP" \
            --arg event "$EVENT_TYPE" \
            --arg session "$SESSION_ID" \
            --arg tool "$TOOL_NAME" \
            --arg tool_id "$TOOL_USE_ID" \
            --arg status "$STATUS" \
            '{timestamp: $ts, event: $event, session_id: $session, tool: $tool, tool_use_id: $tool_id, status: $status}')
        ;;

    stop)
        # Claude finished responding
        LOG_ENTRY=$(jq -n \
            --arg ts "$TIMESTAMP" \
            --arg event "assistant-turn-end" \
            --arg session "$SESSION_ID" \
            '{timestamp: $ts, event: $event, session_id: $session}')
        ;;

    session-end)
        REASON=$(echo "$HOOK_DATA" | jq -r '.reason // "unknown"')

        LOG_ENTRY=$(jq -n \
            --arg ts "$TIMESTAMP" \
            --arg event "$EVENT_TYPE" \
            --arg session "$SESSION_ID" \
            --arg reason "$REASON" \
            '{timestamp: $ts, event: $event, session_id: $session, reason: $reason}')
        ;;

    *)
        LOG_ENTRY=$(jq -n \
            --arg ts "$TIMESTAMP" \
            --arg event "$EVENT_TYPE" \
            --arg session "$SESSION_ID" \
            '{timestamp: $ts, event: $event, session_id: $session}')
        ;;
esac

# Append to log file
echo "$LOG_ENTRY" >> "$LOG_FILE"

# Output empty JSON to indicate success without adding context
echo '{"continue": true, "suppressOutput": true}'

exit 0
