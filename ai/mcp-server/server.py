"""
Blockchain Infrastructure MCP Server

Exposes Terraform stacks, Ansible group_vars, live node health,
block lag monitoring, and load test configs as tools Claude can call
directly inside Claude Code.

Tools:
- list_chains ............. all chains, networks, platforms from terraform/stacks/
- get_versions ............ all pinned client versions from group_vars
- get_chain_config ........ full Ansible config for a given chain
- check_drift ............. compare group_vars vs role defaults
- get_stack_info .......... Terraform stack config for chain/network/platform
- node_health ............. live RPC health check (block height, sync, peers)
- get_block_lag ........... single-shot block lag + latency for one endpoint
- list_endpoint_groups .... all endpoint groups from block-lag-monitor/endpoints.json
- check_endpoint_group .... block lag for all endpoints in a named group
- list_load_test_nodes .... configured test targets from load-test/nodes.json
- list_load_test_suites ... available test suites from load-test/suites.json
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))

from mcp.server.fastmcp import FastMCP

from tools.inventory import (
    scan_chains,
    get_client_versions,
    get_chain_config,
    check_version_drift,
)
from tools.terraform import get_stack_info as _get_stack_info
from tools.node_health import get_node_rpc_health as _get_node_rpc_health
from tools.block_lag import (
    get_block_lag as _get_block_lag,
    list_endpoint_groups as _list_endpoint_groups,
    check_endpoint_group as _check_endpoint_group,
)
from tools.load_test import (
    list_load_test_nodes as _list_load_test_nodes,
    list_load_test_suites as _list_load_test_suites,
)

REPO_ROOT = Path(__file__).resolve().parent.parent.parent

mcp = FastMCP(
    "blockchain-infra",
    instructions=(
        "You are an assistant for a multi-chain blockchain node infrastructure repository. "
        "The repo provisions and configures Ethereum, Arbitrum, Avalanche, and Optimism nodes "
        "on AWS and bare metal using Terraform and Ansible. "
        "Use list_chains or get_versions first to orient yourself before answering questions. "
        "For live node checks, use node_health or get_block_lag with a reachable RPC URL. "
        "For monitoring multiple nodes at once, use list_endpoint_groups then check_endpoint_group."
    ),
)


@mcp.tool()
def list_chains() -> dict:
    """List all chains, networks, and platforms defined in terraform/stacks/."""
    return scan_chains(REPO_ROOT)


@mcp.tool()
def get_versions() -> dict:
    """Return all client versions pinned in ansible/inventory/group_vars."""
    return get_client_versions(REPO_ROOT)


@mcp.tool()
def get_chain_config(chain: str) -> dict:
    """Return the full Ansible group_vars config for a given chain.

    Args:
        chain: Chain name. One of: ethereum, erigon, arbitrum, avalanche, optimism.
    """
    return get_chain_config(REPO_ROOT, chain)


@mcp.tool()
def check_drift() -> dict:
    """Compare group_vars pinned versions against role defaults. Returns any mismatches found."""
    return check_version_drift(REPO_ROOT)


@mcp.tool()
def get_stack_info(chain: str, network: str, platform: str) -> dict:
    """Return Terraform stack config for a given chain, network, and platform.

    Args:
        chain: e.g. ethereum, arbitrum, avalanche, optimism
        network: e.g. mainnet, sepolia, fuji
        platform: e.g. aws, latitude, ovh, aws-ha
    """
    return _get_stack_info(REPO_ROOT, chain, network, platform)


@mcp.tool()
def node_health(rpc_url: str) -> dict:
    """Check live health of a blockchain node via its RPC endpoint.

    Calls eth_blockNumber, eth_syncing, and net_peerCount.
    Works with any EVM-compatible node (Ethereum, Arbitrum, Optimism, Avalanche C-chain).

    The endpoint must be reachable from your local machine.
    Use HAProxy HTTPS URLs for nodes behind a reverse proxy.

    Args:
        rpc_url: JSON-RPC endpoint URL. Example: https://eth.example.com
    """
    return _get_node_rpc_health(rpc_url)


@mcp.tool()
def get_block_lag(rpc_url: str) -> dict:
    """Check block lag for a single RPC endpoint.

    Fetches the latest block timestamp and compares it to current time.
    Returns lag in seconds, a human-readable lag string, and RPC latency.

    Status values:
      synced     - lag under 30s (node is at chain head)
      lagging    - lag 30s to 5min (behind but catching up)
      far_behind - lag over 5min (node is significantly behind)

    The endpoint must be reachable from your local machine.

    Args:
        rpc_url: JSON-RPC endpoint URL. Example: https://eth.example.com
    """
    return _get_block_lag(rpc_url)


@mcp.tool()
def list_endpoint_groups() -> dict:
    """List all endpoint groups configured in tools/block-lag-monitor/endpoints.json.

    Each group is a named set of RPC endpoints you want to monitor together.
    Example groups: eth-mainnet, eth-sepolia, avalanche-mainnet.

    Configure endpoints.json first before using check_endpoint_group.
    """
    return _list_endpoint_groups(REPO_ROOT)


@mcp.tool()
def check_endpoint_group(group: str) -> dict:
    """Check block lag for all endpoints in a named group from endpoints.json.

    Calls get_block_lag for every endpoint in the group and returns a
    comparison showing which nodes are synced, lagging, or unreachable.

    Args:
        group: Group name from endpoints.json. Use list_endpoint_groups to see available groups.
    """
    return _check_endpoint_group(REPO_ROOT, group)


@mcp.tool()
def list_load_test_nodes() -> dict:
    """List all node targets configured in tools/load-test/nodes.json.

    Shows node name, kind (full or archive), and the RPC spec string.
    These are the targets available for load testing with flood_runner.py.
    """
    return _list_load_test_nodes(REPO_ROOT)


@mcp.tool()
def list_load_test_suites() -> dict:
    """List all test suites defined in tools/load-test/suites.json.

    Shows suite name, test methods, request rate ranges, and duration.
    Two suites are available: full (standard RPC methods) and archive (includes trace_ methods).
    """
    return _list_load_test_suites(REPO_ROOT)


if __name__ == "__main__":
    mcp.run()
