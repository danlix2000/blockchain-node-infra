#!/usr/bin/env bash
# Registers the blockchain-infra MCP server with Claude Code.
# Run once after cloning and installing dependencies.
# Works on any machine regardless of clone location.

set -e

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SERVER="$REPO_ROOT/ai/mcp-server/server.py"

# Prefer venv python if it exists, fall back to system python3.
VENV_PYTHON="$REPO_ROOT/.venv/bin/python3"
if [ -f "$VENV_PYTHON" ]; then
  PYTHON="$VENV_PYTHON"
else
  PYTHON="$(which python3)"
fi

echo "Repo root : $REPO_ROOT"
echo "Python    : $PYTHON"
echo "Server    : $SERVER"
echo ""

# Verify mcp package is importable.
if ! "$PYTHON" -c "import mcp" 2>/dev/null; then
  echo "Error: mcp package not found in $PYTHON."
  echo "Run: pip install -r ai/mcp-server/requirements.txt"
  exit 1
fi

claude mcp add blockchain-infra "$PYTHON" -- "$SERVER"
echo ""
echo "Done. Run 'claude' from the repo root, then /mcp inside the session to verify."
