"""
Block lag and endpoint tools for the MCP server.

Reads endpoint groups from tools/block-lag-monitor/endpoints.json and
performs single-shot block lag measurements via JSON-RPC.

Network access note:
  The MCP server runs on your local machine. Endpoints must be reachable
  from your machine (HAProxy HTTPS URLs or public RPC endpoints).
  Private VPC IPs are not reachable unless you are on a VPN or jump host.
"""
import json
import time
from pathlib import Path
import requests


TIMEOUT = 10
ENDPOINTS_FILE = "tools/block-lag-monitor/endpoints.json"

# Lag thresholds in seconds.
LAG_SYNCED = 30
LAG_WARNING = 300


def _rpc(url: str, method: str, params: list = None) -> tuple:
    """Call a JSON-RPC method. Returns (result, latency_ms)."""
    payload = {
        "jsonrpc": "2.0",
        "id": 1,
        "method": method,
        "params": params or [],
    }
    start = time.monotonic()
    resp = requests.post(url, json=payload, timeout=TIMEOUT)
    latency_ms = round((time.monotonic() - start) * 1000, 1)
    resp.raise_for_status()
    data = resp.json()
    if "error" in data:
        raise ValueError(f"RPC error: {data['error']}")
    return data.get("result"), latency_ms


def _lag_human(seconds: float) -> str:
    """Convert lag in seconds to a human-readable string."""
    seconds = int(seconds)
    if seconds < 60:
        return f"{seconds}s"
    if seconds < 3600:
        return f"{seconds // 60}m {seconds % 60}s"
    hours = seconds // 3600
    minutes = (seconds % 3600) // 60
    return f"{hours}h {minutes}m"


def get_block_lag(rpc_url: str) -> dict:
    """
    Single-shot block lag measurement for one RPC endpoint.
    Returns block number, lag in seconds, lag human-readable, and RPC latency.
    """
    if not rpc_url.startswith(("http://", "https://")):
        return {"rpc_url": rpc_url, "reachable": False, "error": "Invalid URL. Must start with http:// or https://"}

    result: dict = {"rpc_url": rpc_url, "reachable": False}

    try:
        block, latency_ms = _rpc(rpc_url, "eth_getBlockByNumber", ["latest", False])

        if not block:
            result["error"] = "No block returned."
            return result

        block_number = int(block["number"], 16)
        block_timestamp = int(block["timestamp"], 16)
        now = int(time.time())
        lag_seconds = now - block_timestamp

        result["reachable"] = True
        result["block_number"] = block_number
        result["block_timestamp"] = block_timestamp
        result["lag_seconds"] = lag_seconds
        result["lag_human"] = _lag_human(lag_seconds)
        result["latency_ms"] = latency_ms

        if lag_seconds <= LAG_SYNCED:
            result["status"] = "synced"
        elif lag_seconds <= LAG_WARNING:
            result["status"] = "lagging"
        else:
            result["status"] = "far_behind"

    except requests.exceptions.ConnectionError:
        result["error"] = "Connection refused. Endpoint not reachable."
    except requests.exceptions.Timeout:
        result["error"] = f"Request timed out after {TIMEOUT}s."
    except requests.exceptions.HTTPError as exc:
        result["error"] = f"HTTP error: {exc}"
    except ValueError as exc:
        result["error"] = str(exc)
    except Exception as exc:
        result["error"] = f"Unexpected error: {exc}"

    return result


def list_endpoint_groups(repo_root: Path) -> dict:
    """
    Read tools/block-lag-monitor/endpoints.json and return all configured endpoint groups.
    Each group is a named set of RPC endpoints (e.g. eth-mainnet, avalanche-mainnet).
    """
    endpoints_file = repo_root / ENDPOINTS_FILE

    if not endpoints_file.exists():
        return {
            "error": f"{ENDPOINTS_FILE} not found.",
            "hint": f"Copy tools/block-lag-monitor/endpoints.json.example to endpoints.json and add your node URLs.",
        }

    data = json.loads(endpoints_file.read_text())

    summary = {}
    for group, endpoints in data.items():
        summary[group] = {
            "endpoint_count": len(endpoints),
            "endpoints": list(endpoints.keys()),
        }

    return {"groups": summary, "total_groups": len(summary)}


def check_endpoint_group(repo_root: Path, group: str) -> dict:
    """
    Check block lag for all endpoints in a named group from endpoints.json.
    Calls get_block_lag for each endpoint and returns a comparison.
    """
    endpoints_file = repo_root / ENDPOINTS_FILE

    if not endpoints_file.exists():
        return {
            "error": f"{ENDPOINTS_FILE} not found.",
            "hint": "Copy endpoints.json.example to endpoints.json and add your node URLs.",
        }

    data = json.loads(endpoints_file.read_text())

    if group not in data:
        return {
            "error": f"Group '{group}' not found.",
            "available_groups": list(data.keys()),
        }

    endpoints = data[group]
    results = {}

    for name, url in endpoints.items():
        results[name] = get_block_lag(url)

    reachable = [n for n, r in results.items() if r.get("reachable")]
    lagging = [n for n, r in results.items() if r.get("status") in ("lagging", "far_behind")]

    return {
        "group": group,
        "total": len(endpoints),
        "reachable": len(reachable),
        "lagging": lagging,
        "results": results,
    }
