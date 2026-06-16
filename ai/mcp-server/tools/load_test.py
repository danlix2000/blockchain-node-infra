"""
Load test config reader tools for the MCP server.

Reads nodes.json and suites.json from tools/load-test/.
Does NOT execute load tests. Use flood_runner.py directly for actual test execution.
"""
import json
from pathlib import Path


NODES_FILE = "tools/load-test/nodes.json"
SUITES_FILE = "tools/load-test/suites.json"


def list_load_test_nodes(repo_root: Path) -> dict:
    """
    Read tools/load-test/nodes.json and return all configured test targets.
    Shows node name, kind (full/archive), and the RPC spec string.
    """
    nodes_file = repo_root / NODES_FILE

    if not nodes_file.exists():
        return {
            "error": f"{NODES_FILE} not found.",
            "hint": "Add your node RPC endpoints to tools/load-test/nodes.json.",
        }

    data = json.loads(nodes_file.read_text())
    nodes = data.get("nodes", [])

    return {
        "total": len(nodes),
        "nodes": [
            {
                "name": n.get("name"),
                "kind": n.get("kind"),
                "spec": n.get("spec"),
            }
            for n in nodes
        ],
    }


def list_load_test_suites(repo_root: Path) -> dict:
    """
    Read tools/load-test/suites.json and return all available test suites.
    Shows suite name, test methods, rate ranges, and duration.
    """
    suites_file = repo_root / SUITES_FILE

    if not suites_file.exists():
        return {
            "error": f"{SUITES_FILE} not found.",
        }

    data = json.loads(suites_file.read_text())
    suites_raw = data.get("suites", {})

    suites = {}
    for suite_name, suite in suites_raw.items():
        common = suite.get("common", {})
        tests = suite.get("tests", [])
        suites[suite_name] = {
            "duration_seconds": common.get("duration"),
            "metrics": common.get("metrics", []),
            "deep_check": common.get("deep_check", False),
            "test_count": len(tests),
            "methods": [t["test"] for t in tests],
            "rate_ranges": {
                t["test"]: {
                    "min": min(t["rates"]),
                    "max": max(t["rates"]),
                    "steps": t["rates"],
                }
                for t in tests
            },
        }

    return {"total_suites": len(suites), "suites": suites}
