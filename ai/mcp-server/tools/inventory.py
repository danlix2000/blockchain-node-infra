"""
Reads Ansible group_vars and returns chain config, versions, and drift info.
"""
from pathlib import Path
import yaml


# Maps chain name to its group_vars directory name.
CHAIN_DIRS = {
    "ethereum": "ethereum",
    "erigon": "erigon",
    "arbitrum": "arbitrum",
    "avalanche": "avalanche",
    "optimism": "optimism",
}

# Version keys to extract per chain.
VERSION_KEYS = {
    "ethereum": ["reth_version", "lighthouse_version", "geth_version", "prysm_version"],
    "erigon": ["erigon_version"],
    "arbitrum": ["arbitrum_nitro_version", "arbitrum_classic_version"],
    "avalanche": ["avalanchego_version"],
    "optimism": ["op_reth_version", "op_node_version"],
}


def _load_yaml(path: Path) -> dict:
    if not path.exists():
        return {}
    with open(path) as f:
        return yaml.safe_load(f) or {}


def _is_vault_ref(value) -> bool:
    return isinstance(value, str) and value.strip().startswith("{{")


def scan_chains(repo_root: Path) -> dict:
    """Scan terraform/stacks/ and return all chains, networks, and platforms."""
    stacks_dir = repo_root / "terraform" / "stacks"

    if not stacks_dir.exists():
        return {"error": "terraform/stacks/ not found"}

    result: dict = {}

    for platform_dir in sorted(stacks_dir.iterdir()):
        if not platform_dir.is_dir():
            continue
        platform = platform_dir.name
        for chain_dir in sorted(platform_dir.iterdir()):
            if not chain_dir.is_dir():
                continue
            chain = chain_dir.name
            networks = sorted(n.name for n in chain_dir.iterdir() if n.is_dir())
            if chain not in result:
                result[chain] = {}
            result[chain][platform] = networks

    return result


def get_client_versions(repo_root: Path) -> dict:
    """Read all group_vars and return every pinned client version."""
    group_vars_dir = repo_root / "ansible" / "inventory" / "group_vars"
    versions: dict = {}

    for chain, dir_name in CHAIN_DIRS.items():
        config = _load_yaml(group_vars_dir / dir_name / "main.yml")
        keys = VERSION_KEYS.get(chain, [])
        chain_versions = {k: config[k] for k in keys if k in config}
        if chain_versions:
            versions[chain] = chain_versions

    return versions


def get_chain_config(repo_root: Path, chain: str) -> dict:
    """Return the full group_vars config for a chain, excluding vault references."""
    dir_name = CHAIN_DIRS.get(chain)

    if not dir_name:
        return {
            "error": f"Unknown chain '{chain}'.",
            "supported": list(CHAIN_DIRS.keys()),
        }

    main_yml = repo_root / "ansible" / "inventory" / "group_vars" / dir_name / "main.yml"
    config = _load_yaml(main_yml)

    if not config:
        return {"error": f"No config found at {main_yml}."}

    # Strip vault references - they are secrets resolved at runtime.
    return {k: v for k, v in config.items() if not _is_vault_ref(v)}


def check_version_drift(repo_root: Path) -> dict:
    """Compare group_vars versions against role defaults. Return any mismatches."""
    group_vars_dir = repo_root / "ansible" / "inventory" / "group_vars"
    roles_dir = repo_root / "ansible" / "roles"

    drift: dict = {}

    for chain, dir_name in CHAIN_DIRS.items():
        group_vars = _load_yaml(group_vars_dir / dir_name / "main.yml")
        role_defaults = _load_yaml(roles_dir / dir_name / "defaults" / "main.yml")

        keys = VERSION_KEYS.get(chain, [])
        chain_drift: dict = {}

        for key in keys:
            gv_val = group_vars.get(key)
            rd_val = role_defaults.get(key)
            if gv_val and rd_val and gv_val != rd_val:
                chain_drift[key] = {
                    "group_vars": gv_val,
                    "role_default": rd_val,
                }

        if chain_drift:
            drift[chain] = chain_drift

    if not drift:
        return {
            "status": "ok",
            "message": "All versions match between group_vars and role defaults.",
        }

    return {"status": "drift_detected", "mismatches": drift}
