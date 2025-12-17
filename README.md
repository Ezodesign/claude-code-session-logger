# Claude Code Session Logger

A hook-based session logging system for [Claude Code](https://claude.com/claude-code) that streams timestamped conversation events to JSONL files, enabling accurate session reconstruction after context overflow.

## Problem

Claude Code conversations can lose context due to:
- Context window overflow requiring summarization
- Network failures or disconnections
- Accidental window closing

Without timestamps during the conversation, it's impossible to accurately reconstruct when activities occurred after the fact.

## Solution

This tool uses Claude Code's hooks system to automatically log events with ISO 8601 timestamps as they happen, creating a persistent audit trail that survives context boundaries.

## Features

- **Automatic logging** via Claude Code hooks (no manual intervention)
- **Timestamped events** with millisecond precision
- **JSONL format** for easy parsing and analysis
- **Session-based organization** with unique session IDs
- **Obsidian export** utility for converting logs to markdown with Dataview frontmatter

## What Gets Logged

| Event | Description |
|-------|-------------|
| `session-start` | Session begins (source, working directory) |
| `user-prompt` | Each user message (truncated preview) |
| `pre-tool` | Tool call initiated (tool name, summary) |
| `post-tool` | Tool call completed (status) |
| `assistant-turn-end` | Claude finishes responding |
| `session-end` | Session ends (reason) |

## Installation

### Quick Install

```bash
git clone https://github.com/ezodesign/claude-code-session-logger.git
cd claude-code-session-logger
./install.sh
```

### Manual Install

1. Copy hook scripts:
   ```bash
   mkdir -p ~/.claude/hooks ~/.claude/session-logs
   cp hooks/session-logger.sh ~/.claude/hooks/
   cp hooks/export-session-to-obsidian.sh ~/.claude/hooks/
   chmod +x ~/.claude/hooks/*.sh
   ```

2. Merge settings into your `~/.claude/settings.json` (see [settings.json](settings.json))

3. Restart Claude Code for hooks to take effect.

## Usage

### Viewing Logs

```bash
# Current session (via symlink)
cat ~/.claude/session-logs/current.jsonl

# Specific session
cat ~/.claude/session-logs/<session-id>.jsonl

# Pretty print
cat ~/.claude/session-logs/current.jsonl | jq .

# List all sessions
ls -la ~/.claude/session-logs/
```

### Exporting to Obsidian

Convert a session log to Obsidian-compatible markdown:

```bash
./hooks/export-session-to-obsidian.sh <session-id> <vault-path> <project-name>
```

Example:
```bash
./hooks/export-session-to-obsidian.sh abc123 \
  "/path/to/obsidian/vault" \
  "My Project"
```

This creates a markdown file with:
- Dataview-compatible frontmatter (date, project, duration, tags)
- Timeline of events with timestamps
- Duration calculation
- Tool call summaries

## Log Format

Each line is a JSON object with ISO 8601 timestamp:

```json
{"timestamp":"2025-12-17T16:44:46.770Z","event":"session-start","session_id":"abc123","source":"startup","cwd":"/path/to/project"}
{"timestamp":"2025-12-17T16:44:50.123Z","event":"user-prompt","session_id":"abc123","prompt_preview":"Help me fix the bug in..."}
{"timestamp":"2025-12-17T16:44:52.456Z","event":"pre-tool","session_id":"abc123","tool":"Read","tool_use_id":"toolu_xyz","summary":"/src/main.py"}
{"timestamp":"2025-12-17T16:44:53.789Z","event":"post-tool","session_id":"abc123","tool":"Read","tool_use_id":"toolu_xyz","status":"success"}
```

## Dependencies

- `jq` - JSON processing (required)
- `gdate` - For millisecond timestamps on macOS (optional, install via `brew install coreutils`)

If `gdate` is not available, timestamps will use second precision.

## File Structure

```
~/.claude/
├── hooks/
│   ├── session-logger.sh           # Main logging script
│   └── export-session-to-obsidian.sh  # Obsidian export
├── session-logs/
│   ├── current.jsonl -> <session>.jsonl  # Symlink to active
│   ├── <session-id-1>.jsonl
│   └── <session-id-2>.jsonl
└── settings.json                   # Hook configuration
```

## Configuration

The hooks are configured in `~/.claude/settings.json`. You can customize:

- **Timeout**: Adjust hook timeout (default 5-10 seconds)
- **Matcher**: Filter which tools are logged (default `*` for all)

See [settings.json](settings.json) for the full configuration.

## Troubleshooting

### Hooks not running

1. Ensure Claude Code is restarted after installation
2. Check hooks are executable: `ls -la ~/.claude/hooks/`
3. Verify settings.json syntax: `jq . ~/.claude/settings.json`

### Missing milliseconds in timestamps

Install GNU coreutils for `gdate`:
```bash
brew install coreutils  # macOS
```

### Log files not created

Check the session-logs directory exists and is writable:
```bash
mkdir -p ~/.claude/session-logs
ls -la ~/.claude/session-logs/
```

## License

MIT License - See [LICENSE](LICENSE)

## Contributing

Contributions welcome! Please open an issue or PR on GitHub.

## Author

Created by [Ezodesign](https://github.com/ezodesign)
