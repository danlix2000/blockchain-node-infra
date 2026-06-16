"""
Live RPC health checks for EVM-compatible blockchain nodes.
"""
from typing import Any
import requests


TIMEOUT = 10


def _rpc(url: str, method: str, params: list = None) -> Any:
    payload = {
        "jsonrpc": "2.0",
        "id": 1,
        "method": method,
        "params": params or [],
    }
    resp = requests.post(url, json=payload, timeout=TIMEOUT)
    resp.raise_for_status()
    data = resp.json()
    if "error" in data:
        raise ValueError(f"RPC error: {data['error']}")
    return data.get("result")


def get_node_rpc_health(rpc_url: str) -> dict:
    """Check node health via JSON-RPC. Returns block height, sync status, and peer count."""
    if not rpc_url.startswith(("http://", "https://")):
        return {"rpc_url": rpc_url, "reachable": False, "error": "Invalid URL. Must start with http:// or https://"}

    result: dict = {"rpc_url": rpc_url, "reachable": False}

    try:
        block_hex = _rpc(rpc_url, "eth_blockNumber")
        if block_hex:
            result["block_height"] = int(block_hex, 16)

        syncing = _rpc(rpc_url, "eth_syncing")
        if syncing is False:
            result["syncing"] = False
            result["sync_status"] = "synced"
        elif isinstance(syncing, dict):
            current = int(syncing.get("currentBlock", "0x0"), 16)
            highest = int(syncing.get("highestBlock", "0x0"), 16)
            result["syncing"] = True
            result["sync_status"] = "syncing"
            result["current_block"] = current
            result["highest_block"] = highest
            result["blocks_behind"] = highest - current

        peer_hex = _rpc(rpc_url, "net_peerCount")
        if peer_hex:
            result["peer_count"] = int(peer_hex, 16)

        result["reachable"] = True

    except requests.exceptions.ConnectionError:
        result["error"] = "Connection refused. Node may be down or RPC port not reachable."
    except requests.exceptions.Timeout:
        result["error"] = f"Request timed out after {TIMEOUT}s."
    except requests.exceptions.HTTPError as exc:
        result["error"] = f"HTTP error: {exc}"
    except ValueError as exc:
        result["error"] = str(exc)
    except Exception as exc:
        result["error"] = f"Unexpected error: {exc}"

    return result
