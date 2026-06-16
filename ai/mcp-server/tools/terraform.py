"""
Reads Terraform stack directories and returns config summaries.
"""
from pathlib import Path
import re


def get_stack_info(repo_root: Path, chain: str, network: str, platform: str) -> dict:
    """Return key config from a Terraform stack directory."""
    stack_dir = repo_root / "terraform" / "stacks" / platform / chain / network

    if not stack_dir.exists():
        return {
            "error": f"Stack not found: {platform}/{chain}/{network}.",
            "available_stacks": _list_available(repo_root),
        }

    result: dict = {
        "path": str(stack_dir.relative_to(repo_root)),
        "chain": chain,
        "network": network,
        "platform": platform,
    }

    vars_tf = stack_dir / "variables.tf"
    if vars_tf.exists():
        result["variables"] = _parse_variables(vars_tf)

    tfvars_example = stack_dir / "terraform.tfvars.example"
    if tfvars_example.exists():
        result["example_config"] = tfvars_example.read_text()

    nodes_example = stack_dir / "nodes.tfvars.example"
    if nodes_example.exists():
        result["example_nodes"] = nodes_example.read_text()

    return result


def _parse_variables(path: Path) -> dict:
    """Extract variable names and descriptions from a variables.tf file."""
    content = path.read_text()
    variables: dict = {}

    pattern = r'variable\s+"(\w+)"\s*\{([^}]*)\}'
    for match in re.finditer(pattern, content, re.DOTALL):
        var_name = match.group(1)
        block = match.group(2)

        desc_match = re.search(r'description\s*=\s*"([^"]*)"', block)
        default_match = re.search(r'default\s*=\s*"?([^"\n]+)"?', block)

        variables[var_name] = {}
        if desc_match:
            variables[var_name]["description"] = desc_match.group(1)
        if default_match:
            variables[var_name]["default"] = default_match.group(1).strip()

    return variables


def _list_available(repo_root: Path) -> list:
    """List all stacks as platform/chain/network strings."""
    stacks_dir = repo_root / "terraform" / "stacks"
    available = []

    if not stacks_dir.exists():
        return available

    for platform_dir in sorted(stacks_dir.iterdir()):
        if not platform_dir.is_dir():
            continue
        for chain_dir in sorted(platform_dir.iterdir()):
            if not chain_dir.is_dir():
                continue
            for network_dir in sorted(chain_dir.iterdir()):
                if network_dir.is_dir():
                    available.append(
                        f"{platform_dir.name}/{chain_dir.name}/{network_dir.name}"
                    )

    return available
