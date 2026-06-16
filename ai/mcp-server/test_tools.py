"""
Smoke test for all MCP tools. Run from the repo root.

Usage:
    python3 ai/mcp-server/test_tools.py

Calls every tool function directly and prints the result.
Does not require Node.js, a running MCP client, or network access.
(Node health and block lag tests are commented out - they require a live node.)
"""
import sys
import json
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))

from tools.inventory import scan_chains, get_client_versions, get_chain_config, check_version_drift
from tools.terraform import get_stack_info
from tools.node_health import get_node_rpc_health
from tools.block_lag import get_block_lag, list_endpoint_groups, check_endpoint_group
from tools.load_test import list_load_test_nodes, list_load_test_suites

REPO_ROOT = Path(__file__).resolve().parent.parent.parent


def show(title: str, result: dict) -> None:
    print(f"\n{'=' * 60}")
    print(f"  {title}")
    print("=" * 60)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    # --- Config tools (read local files, always work) ---
    show("list_chains", scan_chains(REPO_ROOT))
    show("get_versions", get_client_versions(REPO_ROOT))
    show("get_chain_config - optimism", get_chain_config(REPO_ROOT, "optimism"))
    show("check_drift", check_version_drift(REPO_ROOT))
    show("get_stack_info - ethereum/mainnet/aws", get_stack_info(REPO_ROOT, "ethereum", "mainnet", "aws"))

    # --- Block lag monitor tools ---
    show("list_endpoint_groups", list_endpoint_groups(REPO_ROOT))
    # Uncomment and set a real group name to test group checking:
    # show("check_endpoint_group - eth-mainnet", check_endpoint_group(REPO_ROOT, "eth-mainnet"))

    # --- Load test config tools ---
    show("list_load_test_nodes", list_load_test_nodes(REPO_ROOT))
    show("list_load_test_suites", list_load_test_suites(REPO_ROOT))

    # --- Live node tools (require reachable RPC endpoint) ---
    # Uncomment and set your actual node URL to test:
    # show("node_health", get_node_rpc_health("https://your-node.example.com"))
    # show("get_block_lag", get_block_lag("https://your-node.example.com"))
