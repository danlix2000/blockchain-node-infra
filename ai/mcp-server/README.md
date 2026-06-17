# Blockchain Infrastructure MCP Server

A [Model Context Protocol](https://modelcontextprotocol.io) server that exposes this repo's blockchain node infrastructure as tools Claude can call directly inside Claude Code.

Ask Claude questions like:

- "What client versions are configured across all chains?"
- "Show me the full Optimism node config."
- "Are there version mismatches between group_vars and role defaults?"
- "Which of my Ethereum nodes are lagging?"
- "What RPC methods are covered in the archive load test suite?"

Claude calls the MCP tools, reads real repo files and live node endpoints, then answers with actual data.

> Works with both the Claude Code CLI (`claude` in your terminal) and the Claude Code VS Code extension.

---

## Tools

### Config tools (read local files, no network required)

| Tool | What it does |
|------|-------------|
| `list_chains` | Scans `terraform/stacks/` and returns all chains, networks, and platforms |
| `get_versions` | Returns all pinned client versions from `ansible/inventory/group_vars` |
| `get_chain_config` | Returns the full Ansible config for a given chain |
| `check_drift` | Compares group_vars versions against role defaults. Flags any mismatches |
| `get_stack_info` | Returns Terraform variables and example config for a given stack |

### Live node tools (require reachable RPC endpoint)

| Tool | What it does |
|------|-------------|
| `node_health` | Calls a live RPC endpoint and returns block height, sync status, and peer count |
| `get_block_lag` | Fetches the latest block and calculates lag in seconds against current time |

### Block lag monitor tools (require `endpoints.json` configured)

| Tool | What it does |
|------|-------------|
| `list_endpoint_groups` | Lists all named endpoint groups from `tools/block-lag-monitor/endpoints.json` |
| `check_endpoint_group` | Checks block lag for every endpoint in a named group and compares results |

### Load test config tools (require `nodes.json` configured)

| Tool | What it does |
|------|-------------|
| `list_load_test_nodes` | Lists all node targets from `tools/load-test/nodes.json` |
| `list_load_test_suites` | Lists all test suites and their RPC method coverage from `tools/load-test/suites.json` |

---

## Network access

The MCP server runs on your local machine as a subprocess of the Claude Code CLI. This means:

- **Reachable:** Public HTTPS endpoints. HAProxy reverse proxy URLs on your nodes (e.g. `https://eth-full.example.com`).
- **Not reachable:** Private VPC IPs (e.g. `10.70.x.x`). These are only reachable from within the VPC.

For the live node tools to work, your nodes must be behind a reverse proxy with a public HTTPS endpoint, or you must be connected via VPN.

---

## What to configure before first use

The config tools (`list_chains`, `get_versions`, etc.) work immediately from local files with no setup.

The monitoring and load test tools require JSON config files that are gitignored (they contain your private node URLs):

### Block lag monitoring

Copy the example file and add your node RPC URLs:

```bash
cp tools/block-lag-monitor/endpoints.json.example tools/block-lag-monitor/endpoints.json
```

Edit `endpoints.json` and add your node URLs per group:

```json
{
  "eth-mainnet": {
    "full-node-1": "https://eth-full-1.example.com",
    "full-node-2": "https://eth-full-2.example.com",
    "archive-node-1": "https://eth-archive-1.example.com"
  },
  "avalanche-mainnet": {
    "avax-node-1": "https://avax-1.example.com/ext/bc/C/rpc"
  }
}
```

Group names are up to you. Use `list_endpoint_groups` inside Claude to verify what was loaded.

### Load test

Copy and edit the load test node config:

```bash
cp tools/load-test/nodes.json.example tools/load-test/nodes.json
```

Edit `nodes.json` and add your target nodes:

```json
{
  "nodes": [
    { "name": "eth-full", "kind": "full", "spec": "https://eth-full.example.com" },
    { "name": "eth-archive", "kind": "archive", "spec": "https://eth-archive.example.com" }
  ]
}
```

`suites.json` is already committed with `full` and `archive` test suite definitions. No changes needed there unless you want to add custom suites.

---

## Setup

### Step 1. Clone the repo and create a virtual environment

```bash
git clone git@github.com:danlix2000/blockchain-node-infra.git
cd blockchain-node-infra
python3 -m venv .venv
source .venv/bin/activate
```

### Step 2. Install dependencies

```bash
pip install -r ai/mcp-server/requirements.txt
```

### Step 3. Verify the tools work without a client

```bash
python3 ai/mcp-server/test_tools.py
```

You should see JSON output for each config and monitoring config tool. Node health and block lag results are commented out by default since they require live endpoints. Uncomment those lines to test against real nodes.

### Step 4. Register the MCP server

```bash
bash ai/mcp-server/setup-mcp.sh
```

This script auto-detects your repo path and Python binary (uses `.venv` if present, falls back to system `python3`). It registers the server using `claude mcp add` so Claude CLI knows where to find it.

Expected output:

```
Repo root : /your/path/to/blockchain-node-infra
Python    : /your/path/to/blockchain-node-infra/.venv/bin/python3
Server    : /your/path/to/blockchain-node-infra/ai/mcp-server/server.py

Added stdio MCP server blockchain-infra ...
Done. Open Claude Code CLI in this repo and run /mcp to verify.
```

### Step 5. Open Claude Code CLI

Open a terminal inside the repo directory and start the Claude Code CLI:

```bash
cd blockchain-node-infra
claude
```

This opens an interactive Claude session. The MCP server starts automatically in the background when Claude loads.

Alternatively, open this repo folder in VS Code with the Claude Code extension installed. The MCP server connects automatically.

### Step 6. Verify the MCP server is connected

**Claude Code CLI** - inside the session, run `/mcp`:

```
/mcp
```

You should see `blockchain-infra` listed as connected with 11 tools. Press `Esc` to close the dialog and return to the prompt.

![/mcp output showing blockchain-infra connected with 11 tools](img/mcp.png)

**VS Code extension** - in the Claude Code chat panel, run `/mcp`. This opens the MCP servers panel where you should see `blockchain-infra` with a green Connected badge.

![VS Code extension showing blockchain-infra connected](img/caludevscode-ext.png)

If you do not see `blockchain-infra` in either, check that `setup-mcp.sh` completed without errors and that you opened the repo folder (not a parent directory).

### Step 7. Start asking questions

**CLI** - press `Esc` to close the `/mcp` dialog, then type your question.

**VS Code extension** - type your question directly in the Claude Code chat panel.

For example:

```
What client versions are configured across all chains?
```

Claude calls the `get_versions` MCP tool and returns actual data from your repo:

![Claude calling get_versions MCP tool](img/ask-mcp.png)

![Version results for all chains](img/results-client-v.png)

---

## Usage examples

Once connected inside the Claude CLI session, ask anything about the infrastructure.

### Query config and versions

```
What client versions are configured across all chains?
```

```
Are there any version mismatches between group_vars and role defaults?
```

```
Show me the full config for the Optimism chain.
```

```
What Terraform stacks are available for Arbitrum?
```

### Check live node health

```
Check the health of my Ethereum full node at https://eth-full.example.com
```

```
Is the Optimism node at https://op-node.example.com syncing or at chain head?
```

### Check block lag across a group

First make sure `endpoints.json` is configured. Then ask:

```
Which endpoint groups do I have configured for block lag monitoring?
```

```
Check block lag for all nodes in the eth-mainnet group.
```

```
Are any of my Avalanche nodes lagging?
```

### Query load test config

```
What nodes are configured for load testing?
```

```
What RPC methods does the archive load test suite cover?
```

```
What is the request rate range for eth_getLogs in the full suite?
```

---

## Project structure

```
ai/
  mcp-server/
    server.py          - MCP server entry point (FastMCP, stdio transport)
    setup-mcp.sh       - One-time setup. Registers the server with Claude Code CLI
    test_tools.py      - Smoke test. Verifies all tools without a client
    requirements.txt   - Python deps: mcp[cli], pyyaml, requests
    img/               - Screenshots used in this README
    tools/
      inventory.py     - Reads Ansible group_vars (versions, config, drift check)
      terraform.py     - Reads Terraform stack configs
      node_health.py   - Live RPC health (eth_blockNumber, eth_syncing, net_peerCount)
      block_lag.py     - Block lag via eth_getBlockByNumber. Reads endpoints.json
      load_test.py     - Reads load-test/nodes.json and suites.json
```

---

## Requirements

- Python 3.10+
- Claude Code CLI (`claude` command in PATH). Install: `npm install -g @anthropic-ai/claude-code`
- Dependencies from `requirements.txt`

The config tools work entirely from local files with no network access. Live node tools require a reachable HTTPS endpoint from your machine.
