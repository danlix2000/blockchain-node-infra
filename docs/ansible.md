# Ansible

Configuration management and deployment automation for blockchain nodes.

> **Deployment guides:**
> - [Single-Node Deployment](#deployment-scenarios) - Deploy blockchain nodes on AWS, Latitude BM, or OVH BM
> - [HA Multi-Region Deployment](#ha-multi-region-deployment) - Deploy multi-region HA RPC with dedicated HAProxy LBs

## Directory Structure

```
ansible/
├── ansible.cfg              # Ansible configuration
├── requirements.yml         # Galaxy collections
├── playbooks/
│   ├── ethereum.yml         # Docker deployment (Reth+LH, Geth+Prysm)
│   ├── erigon.yml           # Binary deployment (Erigon+Caplin)
│   ├── avalanche.yml        # Docker deployment (AvalancheGo)
│   ├── arbitrum.yml         # Docker deployment (Nitro + Classic)
│   ├── raid.yml             # RAID-0 setup (bare metal)
│   ├── haproxy-lb.yml       # HAProxy LB deployment (HA multi-region)
│   └── site.yml             # Entry point (imports all chain playbooks)
├── inventory/
│   ├── ethereum_mainnet_aws_terraform_state.yml       # Auto-generated (Mainnet AWS)
│   ├── ethereum_mainnet_latitude_terraform_state.yml   # Auto-generated (Mainnet Latitude)
│   ├── ethereum_sepolia_aws_terraform_state.yml        # Auto-generated (Sepolia AWS)
│   ├── ethereum_sepolia_latitude_terraform_state.yml   # Auto-generated (Sepolia Latitude)
│   ├── avalanche_mainnet_aws_terraform_state.yml       # Auto-generated (Avalanche Mainnet AWS)
│   ├── avalanche_fuji_aws_terraform_state.yml          # Auto-generated (Avalanche Fuji AWS)
│   ├── avalanche_mainnet_latitude_terraform_state.yml  # Auto-generated (Avalanche Mainnet Latitude)
│   ├── avalanche_fuji_latitude_terraform_state.yml     # Auto-generated (Avalanche Fuji Latitude)
│   ├── arbitrum_mainnet_aws_terraform_state.yml        # Auto-generated (Arbitrum Mainnet AWS)
│   ├── arbitrum_sepolia_aws_terraform_state.yml        # Auto-generated (Arbitrum Sepolia AWS)
│   ├── arbitrum_mainnet_latitude_terraform_state.yml   # Auto-generated (Arbitrum Mainnet Latitude)
│   ├── arbitrum_sepolia_latitude_terraform_state.yml   # Auto-generated (Arbitrum Sepolia Latitude)
│   ├── *_ovh_terraform_state.yml                       # Auto-generated (OVH)
│   ├── ethereum_mainnet_aws_ha_terraform_state.yml     # Auto-generated (Ethereum HA)
│   ├── arbitrum_mainnet_aws_ha_terraform_state.yml     # Auto-generated (Arbitrum HA)
│   ├── avalanche_mainnet_aws_ha_terraform_state.yml    # Auto-generated (Avalanche HA)
│   ├── ethereum_sepolia_hosts.yml                      # Static inventory (optional)
│   └── group_vars/
│       ├── all/                  # Global defaults (certbot email, data mount)
│       │   └── main.yml
│       ├── ethereum/             # Docker chain config + vault secrets
│       │   ├── main.yml          # Versions, images, ports, vault refs
│       │   └── vault.yml         # Encrypted secrets (ansible-vault create)
│       ├── erigon/               # Erigon binary config + vault secrets
│       │   ├── main.yml          # Version, RPC, Caplin, vault refs
│       │   └── vault.yml         # Encrypted secrets (ansible-vault create)
│       ├── avalanche/            # Avalanche Docker config + vault secrets
│       │   ├── main.yml          # Version, image, ports, C-chain APIs, vault refs
│       │   └── vault.yml         # Encrypted secrets (ansible-vault create)
│       ├── arbitrum/             # Arbitrum Docker config + vault secrets
│       │   ├── main.yml          # Versions, images, ports, L1 RPC refs, vault refs
│       │   └── vault.yml         # Encrypted secrets (ansible-vault create)
│       ├── node_archive/         # Archive node overrides (prune.mode, commitment-history)
│       │   └── main.yml
│       ├── network_mainnet/      # Mainnet network overrides
│       │   └── main.yml
│       ├── network_sepolia/      # Sepolia network overrides (chain, RPC tuning)
│       │   └── main.yml
│       ├── network_fuji/         # Fuji network overrides (avalanche_network: fuji)
│       │   └── main.yml
│       ├── platform_latitude/    # Latitude BM platform overrides
│       │   ├── main.yml          # SSH user, firewall, vault refs for Route 53 creds
│       │   └── vault.yml         # Encrypted Route 53 AWS creds (ansible-vault create)
│       ├── platform_ovh/        # OVH BM platform overrides
│       │   ├── main.yml          # SSH user, firewall, vault refs for Route 53 creds
│       │   └── vault.yml         # Encrypted Route 53 AWS creds (ansible-vault create)
│       └── haproxy_lb/          # HA HAProxy LB config
│           ├── main.yml          # No Docker, health endpoint, vault refs
│           └── vault.yml         # Encrypted secrets (ansible-vault create)
└── roles/
    ├── common/              # System setup, disk, tuning, optional Docker
    ├── raid/                # RAID-0 setup (bare metal, NVMe auto-discovery or explicit disks)
    ├── ethereum/            # Docker client deployment (Reth+LH, Geth+Prysm)
    ├── erigon/              # Erigon binary build (built-in Caplin CL)
    ├── avalanche/           # AvalancheGo Docker deployment (single client)
    ├── arbitrum/            # Arbitrum Docker deployment (Nitro + Classic)
    └── haproxy/             # Reverse proxy (TLS, API key auth, WebSocket)
```

## Inventory (Auto-Generated from Terraform State)

Ansible reads hosts and host variables directly from Terraform state using the `cloud.terraform.terraform_provider` inventory plugin. This plugin reads `ansible_host` resources via `terraform show`. The inventory config file is **auto-generated by Terraform** at `ansible/inventory/` when you run `terraform apply`.

```bash
# Requires: terraform login (or TF_TOKEN_app_terraform_io)
cd ansible
ansible-inventory -i inventory/ethereum_mainnet_aws_terraform_state.yml --list
```

Inventory groups include:
- `ethereum`, `erigon`, `avalanche`, `arbitrum` (role-based, determines which playbook to use)
- `chain_ethereum`, `chain_avalanche`, `chain_arbitrum` (chain-level grouping regardless of role)
- `network_mainnet`, `network_sepolia`, `network_fuji`
- `platform_latitude`, `platform_aws`, `platform_ovh`
- `node_full`, `node_archive`
- HA groups: `haproxy_lb`, `region_us_east_1`, `region_eu_west_1`, `backend_us_east_1`, `backend_eu_west_1`
- `execution_geth`, `execution_reth`, `execution_erigon`, `execution_avalanchego`, `execution_nitro`, `execution_classic`
- `consensus_prysm`, `consensus_lighthouse`, `consensus_caplin`, `consensus_avalanchego`, `consensus_nitro`, `consensus_classic`

> **Note:** The bare chain name (`ethereum`) is NOT used as a group. The `ethereum` group comes only from the role field (`role = "ethereum"` in `nodes.tfvars`). This prevents `group_vars/ethereum/` from overriding `group_vars/erigon/` on Erigon nodes due to Ansible's alphabetical group precedence.

## Roles

### RAID Role
Sets up RAID-0 on bare metal servers for blockchain data storage. Run **before** the main chain playbook.

**Disk selection (priority order):**
1. **Explicit** - pass `raid_disks` via `-e` extra-vars → only those disks are used (recommended for production)
2. **Auto-discovery** (default) - finds unmounted NVMe drives, excludes OS disk and all SATA/SAS

**Behavior:**
- Single disk: uses directly (no RAID array created)
- Multiple disks: creates RAID-0 array (`/dev/md127`)
- Formats with ext4, mounts to `/data` with `noatime,nodiratime`
- Saves mdadm config + updates initramfs for persistence across reboots
- Idempotent: skips entirely if RAID already exists and is mounted

**Variables** (in `roles/raid/defaults/main.yml`):

| Variable | Default | Description |
|----------|---------|-------------|
| `raid_disks` | `[]` | Explicit disk list via `-e` extra-vars (e.g., `[/dev/nvme2n1, /dev/nvme3n1]`). Empty = auto-discover NVMe |
| `raid_device` | `/dev/md127` | RAID array device name (md127 avoids conflict with OS md0/md1) |
| `raid_level` | `0` | RAID level (0 = striped for performance) |
| `raid_fs_type` | `ext4` | Filesystem type |
| `raid_mount_point` | `/data` | Mount point |
| `raid_mount_opts` | `noatime,nodiratime` | Mount options |

**Recommended workflow** (after `terraform apply`):

```bash
# 1. SSH into the server and identify data disks
ssh ubuntu@<server-ip>
lsblk -dpno NAME,TYPE,SIZE,MOUNTPOINT
# Example (2x480GB OS + 2x4TB data):
#   /dev/nvme0n1  disk  447.1G  /        <- OS (skip)
#   /dev/nvme1n1  disk  447.1G           <- OS mirror (skip)
#   /dev/nvme2n1  disk    3.5T           <- data disk (use)
#   /dev/nvme3n1  disk    3.5T           <- data disk (use)
```

```bash
# 2. Run RAID playbook with explicit disks for that host
# Use the hostname from terraform output (e.g., "ash-avalanche-mainnet-full")
ansible-playbook -i inventory/avalanche_mainnet_latitude_terraform_state.yml playbooks/raid.yml --limit ash-avalanche-mainnet-full \
  -e '{"raid_disks":["/dev/nvme2n1","/dev/nvme3n1"]}'

# Or run for a node group (uses auto-discovery if -e not passed)
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/raid.yml --limit node_full
```

> **Auto-discovery fallback:** If `raid_disks` is not passed, the role auto-discovers unmounted NVMe drives (excludes OS disk and SATA/SAS). This works for simple layouts but explicit disks via `-e` are recommended for production - especially when servers have mixed NVMe sizes.
>
> **Why not group_vars?** Each server may have different disk layouts. Passing `raid_disks` via `-e` per host avoids applying a blanket disk list across all servers on a platform.

**Rebuilding an existing RAID** - if the array needs to be recreated (e.g., wrong disks were included):

```bash
# On the server: stop and remove existing array
sudo umount /data
sudo mdadm --stop /dev/md127
sudo mdadm --zero-superblock /dev/nvme0n1 /dev/nvme1n1  # each disk

# Then re-run the playbook with explicit disks
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/raid.yml --limit <hostname> \
  -e '{"raid_disks":["/dev/nvme2n1","/dev/nvme3n1"]}'
```

### Common Role
Prepares the system for running blockchain nodes:
- OS packages and tuning
- Service user creation (chain-specific: `ethereum`/UID 2000 for Ethereum, `avalanche`/UID 2002 for Avalanche)
- Data volume mount (skipped if `/data` already mounted by RAID role)
- Docker installation (skipped when `install_docker: false` for Erigon nodes)

### Server Directory Layout

| Path | Role | Purpose |
|------|------|---------|
| `/etc/ethereum/` | Ethereum, Erigon | Config dir (JWT secret, docker-compose.yml) |
| `/etc/ethereum/docker/` | Ethereum | Docker Compose files + `.env` |
| `/etc/avalanche/` | Avalanche | Config dir (node.json, chain configs) |
| `/etc/avalanche/docker/` | Avalanche | Docker Compose files + `.env` |
| `/etc/arbitrum/` | Arbitrum | Config dir |
| `/etc/arbitrum/docker/` | Arbitrum | Docker Compose files + `.env` |
| `/opt/erigon/` | Erigon | Source code + build artifacts |
| `/opt/erigon/build/bin/erigon` | Erigon | Compiled binary |
| `/opt/erigon/.erigon_version` | Erigon | Version marker (triggers rebuild on mismatch) |
| `/data/` | All | Data mount point (EBS volume or RAID array) |
| `/data/reth/` | Ethereum | Reth execution data |
| `/data/lighthouse/` | Ethereum | Lighthouse consensus data |
| `/data/geth/` | Ethereum | Geth execution data |
| `/data/prysm/` | Ethereum | Prysm consensus data |
| `/data/erigon/datadir/` | Erigon | Erigon data (includes built-in Caplin) |
| `/data/avalanchego/` | Avalanche | AvalancheGo data |
| `/data/arbitrum/` | Arbitrum | Nitro node data |
| `/data/arbitrum-mainnet/` | Arbitrum | Classic node data (pre-Nitro) |

> **Docker roles** (Ethereum, Avalanche, Arbitrum) use `/etc/<chain>/docker/` for Compose files and systemd manages the service. **Erigon** is a native binary at `/opt/erigon/` with a systemd unit pointing to the compiled binary.

### Ethereum Role
Deploys execution + consensus clients via Docker Compose:
- Reth + Lighthouse (archive nodes)
- Geth + Prysm (full nodes)
- UFW firewall configuration (Latitude, OVH bare metal) - opens P2P ports to all, restricts RPC

### Erigon Role
Deploys Erigon v3 as a native binary (no Docker):
- Builds Erigon from source as service user (Go toolchain + `make erigon`)
- Built-in Caplin consensus client (single binary, no separate beacon node)
- Systemd `erigon` service with `LD_LIBRARY_PATH` for `libsilkworm_capi.so`
- Version marker (`/opt/erigon/.erigon_version`) for upgrade detection
- UFW firewall configuration (Latitude, OVH bare metal)
- Supports both Mainnet and Sepolia via group variable precedence

### Avalanche Role
Deploys AvalancheGo via Docker Compose (single container):
- Single client architecture (no separate execution + consensus layers)
- Config via JSON files (`node.json` + `chains/C/config.json`) mounted read-only
- Full vs archive mode controlled via `node_type` in config templates
- Ports: 9650 (HTTP API/RPC), 9651 (P2P staking)
- Health check: `GET /ext/health`
- DB type configurable via `avalanche_db_type` (default: pebbledb)
- UFW firewall configuration (Latitude, OVH bare metal) - opens P2P 9651 to all, restricts HTTP API
- No JWT secret needed

### Arbitrum Role
Deploys Arbitrum nodes via Docker Compose (single container per node):
- Two client types controlled by `execution_client` host variable:
  - `nitro` - `offchainlabs/nitro-node` (current, post-Nitro blocks)
  - `classic` - `offchainlabs/arb-node:v1.4.5-e97c1a4` (**FROZEN** - handles pre-Nitro mainnet history, never update)
- Mainnet archive: deploys both Classic (separate host) + Nitro nodes. Terraform auto-wires `--execution.rpc.classic-redirect` pointing to Classic node's IP when both are in the same stack. For an external classic node, set `classic_redirect_url` in `nodes.tfvars` or `arbitrum_classic_redirect_url` host var in static inventory
- Full vs archive mode controlled by `node_type` (archive: `--init.latest=archive` + `--execution.caching.archive`. Full: `--init.latest=pruned`). Both attempt snapshot download from `snapshot.arbitrum.io`. Archive snapshots discontinued May 2024 so archive nodes fall back to genesis sync
- Classic snapshots available at [snapshot-explorer.arbitrum.io](https://snapshot-explorer.arbitrum.io/)
- Ports: 8547 (HTTP+WS, Nitro), 8547 HTTP + 8548 WS (Classic)
- No inbound P2P ports needed (L2, syncs from sequencer feed)
- UFW firewall configuration (Latitude, OVH bare metal) - deny all incoming, trusted IPs only
- Requires vault secrets: `vault_arbitrum_parent_chain_url` (L1 ETH RPC) and `vault_arbitrum_beacon_url` (L1 beacon port 5052 - must point to a node with full blob retention. Use Lighthouse archive with `--supernode` + `--prune-blobs=false`, or Prysm 7.1.0+ with `--semi-supernode` + `--enable-backfill`)

### HAProxy Role
Deploys HAProxy as a reverse proxy for RPC endpoints on the same node:
- Let's Encrypt TLS via Certbot + AWS Route 53 DNS-01 challenge
- TLS hardening: minimum TLS 1.2, ECDHE+AESGCM/CHACHA ciphers, no TLS session tickets. TLS 1.2 minimum is required for Route 53 health checks (Route 53 does not support TLS 1.3)
- UUID4 API key authentication (`X-API-Key` header or `?apikey=` URL parameter)
- File-based key lookup (keys stored in `/etc/haproxy/api-keys/`, never inline)
- WebSocket upgrade detection with extended timeouts (3600s server/client, 1h tunnel)
- HTTP to HTTPS redirect (port 80 -> 443)
- Auto-renewal via certbot systemd timer + deploy hook (rebuilds PEM bundle, reloads HAProxy)
- Optional HAProxy stats page (localhost:8404) and Prometheus metrics exporter (port 8405)
- UFW firewall rules for ports 80/443 (Latitude, OVH bare metal)

**TLS certificate flow:**
- **AWS EC2:** Certbot uses IAM instance profile for Route 53 DNS validation (no credentials to manage)
- **Bare metal (Latitude, OVH):** AWS credentials deployed from Ansible vault to `/root/.aws/credentials` for Route 53 access

**Multi-backend mode (HA):**
The HAProxy role supports two backend modes controlled by `haproxy_backend_group`:
- **Empty (default):** Single backend on `127.0.0.1` (existing single-node behavior)
- **Set to Ansible group name:** Discovers backend IPs from `hostvars[host].private_ip` in that group. Enables JSON-RPC health checks (`eth_syncing`) and `/health` endpoint for Route 53

The `/health` endpoint (enabled via `haproxy_health_endpoint: true`) returns 200 if at least one backend is healthy, 503 if all are down. Route 53 health checks hit this endpoint to determine failover.

## Configuration

**Docker nodes (Reth+Lighthouse, Geth+Prysm):** Client versions and defaults live in `ansible/inventory/group_vars/ethereum/main.yml`.

**Erigon nodes:** Version and config live in `ansible/inventory/group_vars/erigon/main.yml`. Erigon defaults to **full** mode (no `--prune.mode` flag).

**Avalanche nodes (AvalancheGo):** Version and config live in `ansible/inventory/group_vars/avalanche/main.yml`. Archive vs full mode is controlled via `node_type` in the config templates (pruning, indexing, state-sync). Fuji network overrides in `group_vars/network_fuji/main.yml`.

**Arbitrum nodes (Nitro + Classic):** Client images and config live in `ansible/inventory/group_vars/arbitrum/main.yml`. The `execution_client` host variable (`nitro` or `classic`) drives template branching. Archive mode: `--execution.caching.archive`. Classic snapshots available at [snapshot-explorer.arbitrum.io](https://snapshot-explorer.arbitrum.io/), Nitro archive snapshots discontinued May 2024 (mainnet: only stale 2023 snapshots, sync from genesis or get from operators. Sepolia: no snapshots). Full mode: `--init.latest=pruned` auto-downloads snapshot. Sepolia overrides in `group_vars/network_sepolia/main.yml` (`arbitrum_network: sepolia`).

**Archive overrides:** Archive-specific settings (`erigon_prune_mode: archive`, `erigon_commitment_history: true`) live in `group_vars/node_archive/main.yml`. Applied automatically when `node_type = "archive"` in Terraform or `node_archive` group in static inventory.

**Network overrides:** Network-specific settings in `group_vars/network_mainnet/` and `group_vars/network_sepolia/`. Sepolia overrides apply to both Docker and Erigon nodes (checkpoint sync URL, `ethereum_network: sepolia`, Erigon RPC tuning). Ansible merges group_vars alphabetically - `node_archive` > `network_sepolia` > `ethereum`/`erigon`, so archive and Sepolia values override the base config automatically.

**Checkpoint sync URLs (per network):**

| Network | URL | Provider | Status |
|---------|-----|----------|--------|
| Mainnet | `https://mainnet.checkpoint.sigp.io` | Sigma Prime | Stable |
| Sepolia | `http://unstable.sepolia.beacon-api.nimbus.team` | Nimbus team | Unstable |

Checkpoint sync is optional but recommended - substantially faster than syncing from genesis. Configured in `group_vars/ethereum/main.yml` (mainnet default) and overridden in `group_vars/network_sepolia/main.yml` for Sepolia. Standard Sepolia endpoints (`beaconstate.info`, `ethpandaops.io`, `chainsafe.io`) do not serve blobs, which Lighthouse v8.0.0+ requires for post-Deneb checkpoint sync. If the Nimbus endpoint becomes unavailable, remove the `checkpoint_sync_url` for Sepolia to sync from genesis.

**L2 beacon endpoint:** Arbitrum (and other L2 chains) require an L1 beacon node that retains historical blob data. The `vault_arbitrum_beacon_url` in the Arbitrum vault points to this endpoint (Lighthouse port 5052 by default).

- **Lighthouse archive nodes** (our default): use `--supernode` + `--prune-blobs=false` flags - already set in the `reth-lighthouse.yml.j2` template for `node_type: archive`. Exposes Beacon API on port 5052 for the `/eth/v1/beacon/blob_sidecars/{block_id}` API.
- **Prysm nodes** (Geth+Prysm, if used as L1 beacon): use `--semi-supernode` + `--enable-backfill` + `--blob-retention-epochs=<N>` (Prysm 7.1.0+). Do NOT use `--subscribe-all-data-subnets` - it is deprecated for this use case in Prysm 7.1.0+. See [Arbitrum beacon node docs](https://docs.arbitrum.io/run-arbitrum-node/beacon-nodes-historical-blobs#prysm-consensus-layer-clients).
- **Full nodes (Geth+Prysm or Reth+Lighthouse)** used purely as RPC endpoints: no blob retention flags needed.

**HAProxy configuration:** The HAProxy role is included in both `ethereum.yml` and `erigon.yml` playbooks with tag `haproxy`. Enabled when `haproxy_enabled: true` (set in `group_vars/erigon/main.yml` and `group_vars/ethereum/main.yml`). Backend ports auto-map from execution client ports.

**HAProxy required variables:**

| Variable | Where to set | Purpose |
|----------|-------------|---------|
| `haproxy_domain` | Per-node via Terraform (`domain` in `nodes.tfvars`) | Domain for TLS cert (Route 53 A record auto-created when `route53_zone_id` is set) |
| `haproxy_certbot_email` | `group_vars/all/main.yml` (plaintext) | Let's Encrypt registration email |
| `vault_haproxy_api_key` | `group_vars/<role>/vault.yml` (encrypted) | UUID4 API key for RPC authentication |

**HAProxy secrets (Ansible vault):**

Secrets are stored in per-role encrypted vault files so each node group has its own API key:

| Secret | Vault file | Referenced by |
|--------|-----------|--------------|
| `vault_haproxy_api_key` | `group_vars/erigon/vault.yml` | `haproxy_api_key` in `erigon/main.yml` |
| `vault_haproxy_api_key` | `group_vars/ethereum/vault.yml` | `haproxy_api_key` in `ethereum/main.yml` |
| `vault_haproxy_api_key` | `group_vars/avalanche/vault.yml` | `haproxy_api_key` in `avalanche/main.yml` |
| `vault_haproxy_api_key` | `group_vars/arbitrum/vault.yml` | `haproxy_api_key` in `arbitrum/main.yml` |
| `vault_haproxy_stats_password` | `group_vars/erigon/vault.yml` | `haproxy_stats_password` in `erigon/main.yml` |
| `vault_haproxy_stats_password` | `group_vars/ethereum/vault.yml` | `haproxy_stats_password` in `ethereum/main.yml` |
| `vault_haproxy_stats_password` | `group_vars/avalanche/vault.yml` | `haproxy_stats_password` in `avalanche/main.yml` |
| `vault_haproxy_stats_password` | `group_vars/arbitrum/vault.yml` | `haproxy_stats_password` in `arbitrum/main.yml` |
| `vault_haproxy_api_key` | `group_vars/haproxy_lb/vault.yml` | `haproxy_api_key` in `haproxy_lb/main.yml` (HA LBs) |
| `vault_haproxy_stats_password` | `group_vars/haproxy_lb/vault.yml` | `haproxy_stats_password` in `haproxy_lb/main.yml` (HA LBs) |
| `vault_arbitrum_parent_chain_url` | `group_vars/arbitrum/vault.yml` | L1 ETH RPC endpoint (mainnet or Sepolia) |
| `vault_arbitrum_beacon_url` | `group_vars/arbitrum/vault.yml` | L1 beacon endpoint (Lighthouse port 5052) |
| `vault_haproxy_certbot_aws_access_key` | `group_vars/platform_latitude/vault.yml` | `haproxy_certbot_aws_access_key` in `platform_latitude/main.yml` |
| `vault_haproxy_certbot_aws_secret_key` | `group_vars/platform_latitude/vault.yml` | `haproxy_certbot_aws_secret_key` in `platform_latitude/main.yml` |
| `vault_haproxy_certbot_aws_access_key` | `group_vars/platform_ovh/vault.yml` | `haproxy_certbot_aws_access_key` in `platform_ovh/main.yml` |
| `vault_haproxy_certbot_aws_secret_key` | `group_vars/platform_ovh/vault.yml` | `haproxy_certbot_aws_secret_key` in `platform_ovh/main.yml` |

> AWS EC2 nodes use IAM instance profiles for Certbot Route 53 - no AWS credentials needed. Only bare metal (Latitude, OVH) nodes need the platform vault file.

See the [Ansible Vault Setup](#ansible-vault-setup) section below for step-by-step instructions.

**HAProxy optional variables** (all have defaults in `roles/haproxy/defaults/main.yml`):

| Variable | Default | Purpose |
|----------|---------|---------|
| `haproxy_stats_enabled` | `true` | Stats page on localhost:8404 |
| `haproxy_stats_password` | `""` | Stats page auth password (set via per-role vault) |
| `haproxy_metrics_enabled` | `false` | Prometheus metrics exporter |
| `haproxy_maxconn` | `500000` | Max connections |
| `haproxy_backend_ws_enabled` | `true` | WebSocket backend |
| `haproxy_firewall_enabled` | `false` | UFW rules for 80/443 (enable on BM) |
| `haproxy_tls_min_ver` | `TLSv1.2` | Minimum TLS version (TLS 1.2 required for Route 53 health checks) |
| `haproxy_tls_ciphers` | ECDHE cipher list | TLS 1.2 cipher suite (ECDHE+AESGCM/CHACHA) |
| `haproxy_tls_ciphersuites` | TLS 1.3 suite list | TLS 1.3 cipher suites |

See [Static Inventory Guide](static-inventory.md) for deploying without Terraform.

## Bare Metal Firewall (UFW)

On bare metal platforms (Latitude, OVH), there are no cloud security groups. All chain roles include UFW firewall tasks that are auto-enabled via `group_vars/platform_latitude/main.yml` and `group_vars/platform_ovh/main.yml`. AWS nodes skip firewall setup entirely (Security Groups handle it).

### Configuring Trusted IPs

**Before deploying any bare metal node**, replace the placeholder IPs with your real IPs:

```bash
# Find your VPN/office exit IP
curl -4 ifconfig.me
```

Edit the shared trusted IP list in `group_vars/all/main.yml`:

```yaml
# ansible/inventory/group_vars/all/main.yml
firewall_allowed_ips:
  - { ip: "YOUR_VPN_IP/32", comment: "VPN egress" }          # Replace with real IP
  - { ip: "YOUR_OFFICE_CIDR/24", comment: "Office network" }  # Replace with real CIDR
```

These IPs get **full access** to all ports on every bare metal node (SSH, RPC, metrics, everything). All other incoming traffic is denied except explicitly opened public ports (P2P, HAProxy).

> **Important:** The playbook validates IPs before applying firewall rules. It rejects `YOUR_*` placeholders and RFC 5737 documentation IPs (`203.0.113.0/24`, `198.51.100.0/24`, `192.0.2.0/24`). If you see a validation error, replace all placeholder IPs with real ones.

### Per-Role Override (Optional)

By default all roles use the shared `firewall_allowed_ips` from `group_vars/all/main.yml`. If a specific chain needs different trusted IPs, uncomment and set a per-role override:

```yaml
# Example: ansible/inventory/group_vars/erigon/main.yml
erigon_firewall_allowed_ips:
  - { ip: "YOUR_VPN_IP/32", comment: "VPN egress" }
  - { ip: "10.99.0.0/16", comment: "Erigon-specific monitoring" }
```

Available override variables (if set, takes precedence over `firewall_allowed_ips`): `erigon_firewall_allowed_ips`, `ethereum_firewall_allowed_ips`, `avalanche_firewall_allowed_ips`, `arbitrum_firewall_allowed_ips`.

### Applying Firewall Rules

After updating IPs, apply firewall rules per chain and network (run from `ansible/` directory):

```bash
# Ethereum Docker nodes (Reth+Lighthouse, Geth+Prysm)
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/ethereum.yml --tags firewall
ansible-playbook -i inventory/ethereum_sepolia_latitude_terraform_state.yml playbooks/ethereum.yml --tags firewall

# Erigon nodes
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/erigon.yml --tags firewall
ansible-playbook -i inventory/ethereum_sepolia_latitude_terraform_state.yml playbooks/erigon.yml --tags firewall

# Avalanche nodes
ansible-playbook -i inventory/avalanche_mainnet_latitude_terraform_state.yml playbooks/avalanche.yml --tags firewall
ansible-playbook -i inventory/avalanche_fuji_latitude_terraform_state.yml playbooks/avalanche.yml --tags firewall

# Arbitrum nodes
ansible-playbook -i inventory/arbitrum_mainnet_latitude_terraform_state.yml playbooks/arbitrum.yml --tags firewall
ansible-playbook -i inventory/arbitrum_sepolia_latitude_terraform_state.yml playbooks/arbitrum.yml --tags firewall
```

Replace `latitude` with `ovh` for OVH bare metal nodes. AWS nodes skip firewall (Security Groups handle it).

### What Each Role Opens

| Role | Public Ports | Notes |
|------|-------------|-------|
| Ethereum | 30303/tcp+udp, 9000/tcp+udp, 9001/udp | EL P2P + CL P2P + QUIC |
| Erigon | 30303/tcp+udp, 42069/tcp+udp, 4000/udp, 4001/tcp, 5353/udp | P2P + Torrent + Caplin + DNS |
| Avalanche | 9651/tcp | P2P staking |
| Arbitrum | None | L2 - outbound sequencer feed only |
| HAProxy | 80/tcp, 443/tcp | HTTP redirect + HTTPS |

SSH (22/tcp) and all other ports (RPC, WS, Engine API, metrics) are restricted to trusted IPs in `firewall_allowed_ips` only. Public P2P ports listed above are open to all.

### Firewall Enable/Disable Flags

Each role has a `*_firewall_enabled` flag (default: `false`). On bare metal platforms, these are set to `true` automatically:

```yaml
# group_vars/platform_latitude/main.yml (and platform_ovh/main.yml)
erigon_firewall_enabled: true
ethereum_firewall_enabled: true
avalanche_firewall_enabled: true
arbitrum_firewall_enabled: true
haproxy_firewall_enabled: true
```

To disable firewall for a specific role on bare metal, override it in the host or group vars.

## Ansible Vault Setup

All secrets (API keys, passwords, AWS credentials) are stored in encrypted Ansible vault files. Secrets never exist in plaintext on disk - `ansible-vault create` opens an editor and saves the file encrypted directly.

### How it works

Unencrypted `main.yml` files reference vault variables using `{{ vault_* }}` lookups. The actual secret values live only in encrypted `vault.yml` files. Secrets are scoped per role group so each node type has its own API key:

```
inventory/group_vars/
├── ethereum/
│   ├── main.yml      # haproxy_api_key: "{{ vault_haproxy_api_key | default('') }}"
│   └── vault.yml     # vault_haproxy_api_key: (encrypted, Docker Ethereum nodes)
├── erigon/
│   ├── main.yml      # haproxy_api_key: "{{ vault_haproxy_api_key | default('') }}"
│   └── vault.yml     # vault_haproxy_api_key: (encrypted, Erigon nodes)
├── avalanche/
│   ├── main.yml      # haproxy_api_key: "{{ vault_haproxy_api_key | default('') }}"
│   └── vault.yml     # vault_haproxy_api_key: (encrypted, Avalanche nodes)
├── arbitrum/
│   ├── main.yml      # haproxy_api_key: "{{ vault_haproxy_api_key | default('') }}", arbitrum_parent_chain_url: "{{ vault_arbitrum_parent_chain_url }}"
│   └── vault.yml     # vault_haproxy_api_key, vault_arbitrum_parent_chain_url, vault_arbitrum_beacon_url: (encrypted)
├── haproxy_lb/
│   ├── main.yml      # haproxy_api_key: "{{ vault_haproxy_api_key | default('') }}"
│   └── vault.yml     # vault_haproxy_api_key: (encrypted, HA HAProxy LBs)
└── platform_latitude/
    ├── main.yml      # haproxy_certbot_aws_access_key: "{{ vault_haproxy_certbot_aws_* | default('') }}"
    └── vault.yml     # vault_haproxy_certbot_aws_*: (encrypted, Latitude BM only)
```

### Required vault variables

**Per-role** (`group_vars/erigon/vault.yml`, `group_vars/ethereum/vault.yml`, `group_vars/avalanche/vault.yml`, `group_vars/arbitrum/vault.yml`) - all deployments:

| Variable | Purpose |
|----------|---------|
| `vault_haproxy_api_key` | UUID4 API key for RPC authentication |
| `vault_haproxy_stats_password` | HAProxy stats page password |

> Create a separate vault for each role you deploy. Use different API keys per role group.

**Arbitrum only** (`group_vars/arbitrum/vault.yml`) - additional L1 connection secrets:

| Variable | Purpose |
|----------|---------|
| `vault_arbitrum_parent_chain_url` | L1 ETH RPC (mainnet or Sepolia endpoint) |
| `vault_arbitrum_beacon_url` | L1 beacon endpoint (Lighthouse port 5052) |

**HA HAProxy LBs** (`group_vars/haproxy_lb/vault.yml`) - HA multi-region only:

| Variable | Purpose |
|----------|---------|
| `vault_haproxy_api_key` | UUID4 API key for HA LB RPC authentication |
| `vault_haproxy_stats_password` | HAProxy stats page password |

> Shared across chains - create once, skip if already exists for another chain.

**Bare metal** (`group_vars/platform_latitude/vault.yml`, `group_vars/platform_ovh/vault.yml`) - bare metal only:

| Variable | Purpose |
|----------|---------|
| `vault_haproxy_certbot_aws_access_key` | IAM access key (Route 53 permissions for Certbot) |
| `vault_haproxy_certbot_aws_secret_key` | IAM secret key |

> AWS EC2 nodes use IAM instance profiles - no AWS credentials needed in vault.

### Step 1: Create vault password file

Create the vault password file referenced by `ansible.cfg` (`vault_password_file = .vault_password`):

```bash
cd ansible
echo "your-vault-password" > .vault_password
chmod 600 .vault_password
```

> `.vault_password` is in `.gitignore` - never commit this file. Store the password securely and share it with team members out-of-band.

### Step 2: Create per-role vaults (API key + stats password)

Each role group gets its own vault so different node types use different API keys. `ansible-vault create` opens your `$EDITOR` and saves encrypted on disk - secrets never touch disk in plaintext.

Create one vault per role you deploy:

```bash
cd ansible

# --- Docker nodes (Reth+Lighthouse, Geth+Prysm) ---
uuidgen  # Generate a UUID4 API key, copy the output
ansible-vault create inventory/group_vars/ethereum/vault.yml

# --- Erigon nodes (Erigon+Caplin) ---
uuidgen  # Generate a DIFFERENT UUID4 for Erigon nodes
ansible-vault create inventory/group_vars/erigon/vault.yml

# --- Avalanche nodes (AvalancheGo) ---
uuidgen  # Generate a DIFFERENT UUID4 for Avalanche nodes
ansible-vault create inventory/group_vars/avalanche/vault.yml

# --- HA HAProxy LBs (multi-region setup only) ---
uuidgen  # Generate a DIFFERENT UUID4 for HA LBs
ansible-vault create inventory/group_vars/haproxy_lb/vault.yml
```

Your editor opens for each file. Add the required variables, save, and close:

```yaml
---
vault_haproxy_api_key: "<paste-your-generated-uuid4>"
vault_haproxy_stats_password: "<your-stats-password>"
```

> Use a different `uuidgen` output for each role group. This isolates API keys so compromising one key does not expose other node types.

Verify the files are encrypted:

```bash
# Should show $ANSIBLE_VAULT;1.1;AES256 header
head -1 inventory/group_vars/erigon/vault.yml

# View decrypted content (read-only)
ansible-vault view inventory/group_vars/erigon/vault.yml
ansible-vault view inventory/group_vars/ethereum/vault.yml
ansible-vault view inventory/group_vars/avalanche/vault.yml
ansible-vault view inventory/group_vars/haproxy_lb/vault.yml   # HA LBs
```

### Step 3: Create bare metal vault (AWS credentials for Certbot)

Skip this step for AWS-only deployments (EC2 uses IAM instance profiles).

Create an IAM user with Route 53 permissions (`route53:GetChange`, `route53:ListHostedZones`, `route53:ListHostedZonesByName`, `route53:ChangeResourceRecordSets`) and generate access keys in the AWS console.

```bash
# Create the encrypted vault file (opens your $EDITOR)
ansible-vault create inventory/group_vars/platform_latitude/vault.yml  # Latitude BM
ansible-vault create inventory/group_vars/platform_ovh/vault.yml       # OVH BM
```

Your editor opens. Add the AWS credentials, save, and close:

```yaml
---
vault_haproxy_certbot_aws_access_key: "<iam-access-key>"
vault_haproxy_certbot_aws_secret_key: "<iam-secret-key>"
```

### Step 4: Set deployment config (plaintext)

Edit `group_vars/all/main.yml` and set the certbot email:

```yaml
# group_vars/all/main.yml
haproxy_certbot_email: "your-real-email@yourcompany.com"
```

> **AWS:** `haproxy_domain` is set per-node via Terraform (`domain` field in `nodes.tfvars`). Terraform creates Route 53 A records and passes `haproxy_domain` as a host variable automatically.
>
> **Bare metal (Latitude/OVH):** Add `domain` in `nodes.tfvars` and `route53_zone_id` in `terraform.tfvars` - Terraform creates Route 53 A records and passes `haproxy_domain` to Ansible automatically (same as AWS). Requires `AWS_ACCESS_KEY_ID` + `AWS_SECRET_ACCESS_KEY` env vars. Without Route 53, skip `route53_zone_id` and create the A record manually in your DNS provider.

### Managing vault files

```bash
# Edit encrypted vault (opens editor, re-encrypts on save)
ansible-vault edit inventory/group_vars/erigon/vault.yml
ansible-vault edit inventory/group_vars/ethereum/vault.yml
ansible-vault edit inventory/group_vars/avalanche/vault.yml
ansible-vault edit inventory/group_vars/haproxy_lb/vault.yml
ansible-vault edit inventory/group_vars/platform_latitude/vault.yml
ansible-vault edit inventory/group_vars/platform_ovh/vault.yml

# View encrypted vault (read-only, prints to terminal)
ansible-vault view inventory/group_vars/erigon/vault.yml
ansible-vault view inventory/group_vars/ethereum/vault.yml
ansible-vault view inventory/group_vars/avalanche/vault.yml
ansible-vault view inventory/group_vars/haproxy_lb/vault.yml

# Re-key (change vault password across all vault files)
ansible-vault rekey inventory/group_vars/erigon/vault.yml
ansible-vault rekey inventory/group_vars/ethereum/vault.yml
ansible-vault rekey inventory/group_vars/avalanche/vault.yml
ansible-vault rekey inventory/group_vars/haproxy_lb/vault.yml
ansible-vault rekey inventory/group_vars/platform_latitude/vault.yml
ansible-vault rekey inventory/group_vars/platform_ovh/vault.yml
```

## Usage

Install dependencies:

```bash
cd ansible
ansible-galaxy collection install -r requirements.yml
```

### Prerequisites

All Ansible commands run from the `ansible/` directory:

```bash
cd ansible
export TF_TOKEN_app_terraform_io="your-api-token"
export ANSIBLE_PRIVATE_KEY_FILE=~/.ssh/your-key.pem
```

> **HA Multi-Region:** Skip `ANSIBLE_PRIVATE_KEY_FILE` - SSH keys are configured per-region via `ssh_private_key_file` in `terraform.tfvars` and embedded in each host's inventory variables automatically. See [HA Multi-Region Deployment](#ha-multi-region-deployment).

Host key checking is enabled. Ensure hosts are present in `~/.ssh/known_hosts` before deployment.

> **Finding hostnames:** Hostnames and IPs are shown in `terraform apply` output and stored in Terraform state. Use `--limit <hostname>` to target a specific node (e.g., `--limit node_full`). To list all hostnames in an inventory: `ansible-inventory -i inventory/<file>.yml --list | jq -r '.all.children'` or `ansible -i inventory/<file>.yml all --list-hosts`.

### Playbook Selection

Match the playbook to the `role` field in your `nodes.tfvars`:

| `role` in nodes.tfvars | Playbook | Clients | Deployment |
|------------------------|----------|---------|------------|
| `ethereum` | `playbooks/ethereum.yml` | Geth+Prysm, Reth+Lighthouse | Docker |
| `erigon` | `playbooks/erigon.yml` | Erigon+Caplin | Binary build |
| `avalanche` | `playbooks/avalanche.yml` | AvalancheGo | Docker |
| `arbitrum` | `playbooks/arbitrum.yml` | Nitro, Classic (FROZEN) | Docker |
| HA HAProxy LB | `playbooks/haproxy-lb.yml` | HAProxy (no blockchain clients) | System package |

If your inventory has nodes with different roles, run each playbook separately with `--limit`.

> The `haproxy-lb.yml` playbook is only used with the HA multi-region setup. It deploys dedicated HAProxy load balancers that proxy to backend blockchain nodes. See [HA Multi-Region Deployment](#ha-multi-region-deployment).

### Inventory File Selection

Pick the inventory file that matches your platform and network:

| Chain | Platform | Network | Inventory File |
|-------|----------|---------|----------------|
| Ethereum | AWS | Mainnet | `inventory/ethereum_mainnet_aws_terraform_state.yml` |
| Ethereum | AWS | Sepolia | `inventory/ethereum_sepolia_aws_terraform_state.yml` |
| Ethereum | Latitude BM | Mainnet | `inventory/ethereum_mainnet_latitude_terraform_state.yml` |
| Ethereum | Latitude BM | Sepolia | `inventory/ethereum_sepolia_latitude_terraform_state.yml` |
| Avalanche | AWS | Mainnet | `inventory/avalanche_mainnet_aws_terraform_state.yml` |
| Avalanche | AWS | Fuji | `inventory/avalanche_fuji_aws_terraform_state.yml` |
| Avalanche | Latitude BM | Mainnet | `inventory/avalanche_mainnet_latitude_terraform_state.yml` |
| Avalanche | Latitude BM | Fuji | `inventory/avalanche_fuji_latitude_terraform_state.yml` |
| Arbitrum | AWS | Mainnet | `inventory/arbitrum_mainnet_aws_terraform_state.yml` |
| Arbitrum | AWS | Sepolia | `inventory/arbitrum_sepolia_aws_terraform_state.yml` |
| Arbitrum | Latitude BM | Mainnet | `inventory/arbitrum_mainnet_latitude_terraform_state.yml` |
| Arbitrum | Latitude BM | Sepolia | `inventory/arbitrum_sepolia_latitude_terraform_state.yml` |
| Ethereum | OVH BM | Mainnet | `inventory/ethereum_mainnet_ovh_terraform_state.yml` |
| Ethereum | OVH BM | Sepolia | `inventory/ethereum_sepolia_ovh_terraform_state.yml` |
| Avalanche | OVH BM | Mainnet | `inventory/avalanche_mainnet_ovh_terraform_state.yml` |
| Avalanche | OVH BM | Fuji | `inventory/avalanche_fuji_ovh_terraform_state.yml` |
| Arbitrum | OVH BM | Mainnet | `inventory/arbitrum_mainnet_ovh_terraform_state.yml` |
| Arbitrum | OVH BM | Sepolia | `inventory/arbitrum_sepolia_ovh_terraform_state.yml` |
| Ethereum | AWS HA | Mainnet | `inventory/ethereum_mainnet_aws_ha_terraform_state.yml` |
| Arbitrum | AWS HA | Mainnet | `inventory/arbitrum_mainnet_aws_ha_terraform_state.yml` |
| Avalanche | AWS HA | Mainnet | `inventory/avalanche_mainnet_aws_ha_terraform_state.yml` |

### Deployment Scenarios

> **Before deploying:** If you need HAProxy (TLS + API key auth), complete the [Ansible Vault Setup](#ansible-vault-setup) first. Without vault files, HAProxy deploys without API key protection. You can add vault files later and re-run with `--tags haproxy`.

#### Single role - all nodes same type

When all nodes in the inventory use the same role:

```bash
# All Docker nodes (Geth+Prysm, Reth+Lighthouse) - AWS Mainnet
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/ethereum.yml

# All Erigon nodes (binary build) - AWS Mainnet
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/erigon.yml

# All Erigon nodes - AWS Sepolia
ansible-playbook -i inventory/ethereum_sepolia_aws_terraform_state.yml playbooks/erigon.yml

# All Docker nodes - AWS Sepolia
ansible-playbook -i inventory/ethereum_sepolia_aws_terraform_state.yml playbooks/ethereum.yml
```

#### Mixed roles - Ethereum + Erigon on the same platform

When your `nodes.tfvars` has nodes with different roles (e.g., a Geth+Prysm full node and an Erigon archive node), run each playbook separately with `--limit`:

```bash
# Step 1: Deploy the Ethereum full node (Geth+Prysm, Docker)
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/ethereum.yml --limit node_full

# Step 2: Deploy the Erigon archive node (binary build)
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/erigon.yml --limit node_archive
```

Without `--limit`, the playbook runs against all nodes. Using `--limit` avoids unnecessary connection attempts to nodes that belong to a different role.

#### Specific node only

Deploy or reconfigure a single node:

```bash
# Docker full node only
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/ethereum.yml --limit node_full

# Docker archive node only
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/ethereum.yml --limit node_archive

# Erigon full node only (AWS)
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/erigon.yml --limit node_full

# Erigon archive node only (AWS)
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/erigon.yml --limit node_archive

# Erigon full node only (Latitude BM)
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/erigon.yml --limit node_full

# Multiple node groups
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/ethereum.yml --limit "node_full,node_archive"
```

#### Bare Metal (RAID-0 + node deployment)

Bare metal servers (Latitude, OVH) may have multiple data disks. Run RAID setup first:

```bash
# Step 1: Verify connectivity
ansible -i inventory/ethereum_mainnet_latitude_terraform_state.yml all -m ping  # Latitude
# ansible -i inventory/ethereum_mainnet_ovh_terraform_state.yml all -m ping     # OVH

# Step 2: Setup RAID-0 (NVMe disks only by default)
# To specify disks explicitly, pass via -e extra-vars per host:
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/raid.yml --limit <hostname> \
  -e '{"raid_disks":["/dev/nvme2n1","/dev/nvme3n1"]}'
# OVH:
# ansible-playbook -i inventory/ethereum_mainnet_ovh_terraform_state.yml playbooks/raid.yml --limit <hostname> \
#   -e '{"raid_disks":["/dev/nvme2n1","/dev/nvme3n1"]}'
# Or run with auto-discovery (NVMe only, excludes OS disk):
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/raid.yml
# ansible-playbook -i inventory/ethereum_mainnet_ovh_terraform_state.yml playbooks/raid.yml    # OVH

# Step 3: Deploy nodes (choose the correct playbook for your role)
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/ethereum.yml   # Docker nodes (Latitude)
# ansible-playbook -i inventory/ethereum_mainnet_ovh_terraform_state.yml playbooks/ethereum.yml      # Docker nodes (OVH)
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/erigon.yml     # Erigon nodes (Latitude)
# ansible-playbook -i inventory/ethereum_mainnet_ovh_terraform_state.yml playbooks/erigon.yml        # Erigon nodes (OVH)
```

For mixed roles on bare metal:

```bash
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/raid.yml                          # Latitude
# ansible-playbook -i inventory/ethereum_mainnet_ovh_terraform_state.yml playbooks/raid.yml                             # OVH
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/ethereum.yml --limit node_full    # Latitude
# ansible-playbook -i inventory/ethereum_mainnet_ovh_terraform_state.yml playbooks/ethereum.yml --limit node_full       # OVH
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/erigon.yml --limit node_archive   # Latitude
# ansible-playbook -i inventory/ethereum_mainnet_ovh_terraform_state.yml playbooks/erigon.yml --limit node_archive      # OVH
```

RAID on a specific node only:

```bash
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/raid.yml --limit node_full
```

#### Avalanche nodes (Mainnet + Fuji)

AvalancheGo runs as a single Docker container. Fuji network overrides in `group_vars/network_fuji/main.yml`.

```bash
# Avalanche Mainnet - AWS
ansible-playbook -i inventory/avalanche_mainnet_aws_terraform_state.yml playbooks/avalanche.yml

# Avalanche Mainnet - Latitude BM (RAID first if multiple disks)
ansible-playbook -i inventory/avalanche_mainnet_latitude_terraform_state.yml playbooks/raid.yml
ansible-playbook -i inventory/avalanche_mainnet_latitude_terraform_state.yml playbooks/avalanche.yml

# Avalanche Mainnet - OVH BM (RAID first if multiple disks)
ansible-playbook -i inventory/avalanche_mainnet_ovh_terraform_state.yml playbooks/raid.yml
ansible-playbook -i inventory/avalanche_mainnet_ovh_terraform_state.yml playbooks/avalanche.yml

# Avalanche Fuji - AWS
ansible-playbook -i inventory/avalanche_fuji_aws_terraform_state.yml playbooks/avalanche.yml

# Avalanche Fuji - Latitude BM (RAID first if multiple disks)
ansible-playbook -i inventory/avalanche_fuji_latitude_terraform_state.yml playbooks/raid.yml
ansible-playbook -i inventory/avalanche_fuji_latitude_terraform_state.yml playbooks/avalanche.yml

# Avalanche Fuji - OVH BM (RAID first if multiple disks)
ansible-playbook -i inventory/avalanche_fuji_ovh_terraform_state.yml playbooks/raid.yml
ansible-playbook -i inventory/avalanche_fuji_ovh_terraform_state.yml playbooks/avalanche.yml

# Specific node only
ansible-playbook -i inventory/avalanche_mainnet_aws_terraform_state.yml playbooks/avalanche.yml --limit node_full
ansible-playbook -i inventory/avalanche_mainnet_aws_terraform_state.yml playbooks/avalanche.yml --limit node_archive
```

#### Arbitrum nodes (Mainnet + Sepolia)

Arbitrum syncs from the sequencer feed (L2) - no P2P setup needed. Mainnet requires both Classic and Nitro nodes on separate hosts. Terraform auto-wires the redirect URL.

```bash
# Arbitrum Mainnet - AWS (Classic archive + Nitro archive/full)
ansible-playbook -i inventory/arbitrum_mainnet_aws_terraform_state.yml playbooks/arbitrum.yml

# Arbitrum Mainnet - Latitude BM (RAID first if multiple disks)
ansible-playbook -i inventory/arbitrum_mainnet_latitude_terraform_state.yml playbooks/raid.yml
ansible-playbook -i inventory/arbitrum_mainnet_latitude_terraform_state.yml playbooks/arbitrum.yml

# Arbitrum Mainnet - OVH BM (RAID first if multiple disks)
ansible-playbook -i inventory/arbitrum_mainnet_ovh_terraform_state.yml playbooks/raid.yml
ansible-playbook -i inventory/arbitrum_mainnet_ovh_terraform_state.yml playbooks/arbitrum.yml

# Arbitrum Sepolia - AWS (Nitro only - no Classic node)
ansible-playbook -i inventory/arbitrum_sepolia_aws_terraform_state.yml playbooks/arbitrum.yml

# Arbitrum Sepolia - Latitude BM
ansible-playbook -i inventory/arbitrum_sepolia_latitude_terraform_state.yml playbooks/raid.yml
ansible-playbook -i inventory/arbitrum_sepolia_latitude_terraform_state.yml playbooks/arbitrum.yml

# Arbitrum Sepolia - OVH BM
ansible-playbook -i inventory/arbitrum_sepolia_ovh_terraform_state.yml playbooks/raid.yml
ansible-playbook -i inventory/arbitrum_sepolia_ovh_terraform_state.yml playbooks/arbitrum.yml

# Specific node only
ansible-playbook -i inventory/arbitrum_mainnet_aws_terraform_state.yml playbooks/arbitrum.yml --limit node_full
ansible-playbook -i inventory/arbitrum_mainnet_aws_terraform_state.yml playbooks/arbitrum.yml --limit node_archive
```

#### HAProxy only

Deploy or update HAProxy without touching the node:

```bash
# HAProxy only - Erigon nodes
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/erigon.yml --tags haproxy

# HAProxy only - Docker nodes
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/ethereum.yml --tags haproxy

# HAProxy only - Avalanche nodes
ansible-playbook -i inventory/avalanche_mainnet_aws_terraform_state.yml playbooks/avalanche.yml --tags haproxy

# HAProxy only - Arbitrum nodes
ansible-playbook -i inventory/arbitrum_mainnet_aws_terraform_state.yml playbooks/arbitrum.yml --tags haproxy

# HAProxy only - Latitude BM
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/erigon.yml --tags haproxy

# HAProxy only - OVH BM
ansible-playbook -i inventory/ethereum_mainnet_ovh_terraform_state.yml playbooks/erigon.yml --tags haproxy

# Deploy node without HAProxy
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/erigon.yml --skip-tags haproxy
```

#### Static inventory (no Terraform)

For manually provisioned servers (see [Static Inventory Guide](static-inventory.md)):

```bash
ansible-playbook -i inventory/ethereum_sepolia_hosts.yml playbooks/erigon.yml
```

#### Dry-run

Preview changes without applying:

```bash
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/erigon.yml --check --diff
```

### HA Multi-Region Deployment

The HA setup uses a single inventory file for all regions. Backend blockchain nodes and dedicated HAProxy LBs are deployed separately using different playbooks.

**Prerequisites:**
- Terraform HA stack deployed (`terraform/stacks/aws-ha/ethereum/mainnet/`)
- Certbot email set in `inventory/group_vars/all/main.yml` (Let's Encrypt registration - playbook rejects placeholder emails):
  ```yaml
  haproxy_certbot_email: "your-real-email@yourcompany.com"
  ```
- Both vault files created (Ansible loads vault files for every group a host belongs to):
  ```bash
  # HAProxy LB nodes - real secrets
  ansible-vault create inventory/group_vars/haproxy_lb/vault.yml
  # vault_haproxy_api_key: "your-uuid4-api-key"
  # vault_haproxy_stats_password: "your-stats-password"

  # Backend ethereum nodes - empty (HAProxy is on dedicated nodes, not co-located)
  ansible-vault create inventory/group_vars/ethereum/vault.yml
  # vault_haproxy_api_key: ""
  # vault_haproxy_stats_password: ""
  ```
- SSH keys: Each region can use a different key pair. Set `ssh_private_key_file` per region in `terraform.tfvars` - Terraform embeds the key path as `ansible_ssh_private_key_file` in each host's inventory variables. No `ANSIBLE_PRIVATE_KEY_FILE` export needed.

```bash
# Step 1: Verify connectivity to all nodes (both regions)
ansible -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml all -m ping

# Step 2: Deploy backend blockchain nodes (all regions at once)
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/ethereum.yml

# Step 3: Deploy HAProxy LBs (all regions at once)
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml
```

**Target specific region:**

```bash
# Backend nodes in us-east-1 only
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/ethereum.yml --limit region_us_east_1

# HAProxy LBs in eu-west-1 only
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml --limit region_eu_west_1

# All nodes in a region (backends + HAProxy)
ansible -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml region_us_east_1 -m ping
```

**HAProxy LB config only (no node changes):**

```bash
# Update HAProxy config on all LBs
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml --tags haproxy

# Update HAProxy in one region
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml --tags haproxy --limit region_us_east_1
```

**HA inventory groups:**

The HA inventory contains additional groups for region-aware targeting:

| Group | Contains | Purpose |
|-------|----------|---------|
| `haproxy_lb` | All HAProxy LB nodes | Target for `haproxy-lb.yml` playbook |
| `region_us_east_1` | All nodes in us-east-1 | Region-level `--limit` |
| `region_eu_west_1` | All nodes in eu-west-1 | Region-level `--limit` |
| `backend_us_east_1` | Backend nodes in us-east-1 | HAProxy template backend discovery |
| `backend_eu_west_1` | Backend nodes in eu-west-1 | HAProxy template backend discovery |

Each HAProxy LB has a host variable `haproxy_backend_group` (e.g., `backend_us_east_1`) that tells the HAProxy template which Ansible group contains its backends. The template discovers backend IPs via `hostvars[host].private_ip`.

**HA vault setup:**

Create a separate vault for the HA HAProxy LBs (separate from per-chain node vaults):

```bash
uuidgen  # Generate a UUID4 API key for HA LBs
ansible-vault create inventory/group_vars/haproxy_lb/vault.yml
```

Add:

```yaml
---
vault_haproxy_api_key: "<paste-your-generated-uuid4>"
vault_haproxy_stats_password: "<your-stats-password>"
```

> Backend blockchain nodes in the HA setup do NOT run HAProxy (`haproxy_enabled: false`). Only the dedicated HAProxy LB instances serve traffic.

**HA deployment result:**

After a successful deployment, Route 53 health checks show all 6 checks healthy (4 per-endpoint + 2 calculated) and the two latency-based A records return the correct HAProxy EIPs per region:

Route 53 health checks - all 6 healthy:

![Route 53 health checks all healthy](../images/ha-aws/route53-health-checks-all-healthy.png)

Route 53 DNS latency-based A records (one per region, each with two HAProxy EIPs):

![Route 53 DNS latency routing](../images/ha-aws/route53-dns-latency-routing.png)

HAProxy `/health` endpoint on all four nodes returns `200 OK`:

![HAProxy health endpoint all nodes](../images/ha-aws/haproxy-health-endpoint-all-nodes.png)

RPC `eth_blockNumber` direct to each HAProxy EIP (bypasses DNS routing, shows both regions serving blocks):

![HAProxy RPC block number per node](../images/ha-aws/haproxy-rpc-block-number-per-node.png)

RPC via HA domain (Route 53 latency routing resolves to nearest region):

![HAProxy RPC via domain](../images/ha-aws/haproxy-rpc-via-domain.png)

### HA Multi-Region - Arbitrum

Same architecture as Ethereum HA but with Arbitrum-specific differences:

- **No inbound P2P ports** - Arbitrum L2 syncs from the sequencer feed only
- **RPC port 8547** - HTTP and WS on the same port (no split like Ethereum 8545/8546)
- **Single client type** - only `nitro` (no EL+CL split). `execution_client` and `consensus_client` are hardcoded to `nitro`
- **Health check URI** - uses default `/` (Arbitrum Nitro accepts JSON-RPC at root)
- **Inventory file** - `inventory/arbitrum_mainnet_aws_ha_terraform_state.yml`
- **Terraform stack** - `terraform/stacks/aws-ha/arbitrum/mainnet/`

**Prerequisites:**
- Terraform HA Arbitrum stack deployed
- Certbot email set in `group_vars/all/main.yml`
- Vault files created:
  ```bash
  ansible-vault create inventory/group_vars/haproxy_lb/vault.yml
  # vault_haproxy_api_key: "your-uuid4-api-key"
  # vault_haproxy_stats_password: "your-stats-password"

  ansible-vault create inventory/group_vars/arbitrum/vault.yml
  # vault_haproxy_api_key: ""
  # vault_haproxy_stats_password: ""
  # vault_arbitrum_parent_chain_url: "https://your-eth-l1-rpc"
  # vault_arbitrum_beacon_url: "http://your-beacon:5052"
  ```

```bash
# Step 1: Verify connectivity
ansible -i inventory/arbitrum_mainnet_aws_ha_terraform_state.yml all -m ping

# Step 2: Deploy backend Arbitrum nodes (all regions)
ansible-playbook -i inventory/arbitrum_mainnet_aws_ha_terraform_state.yml playbooks/arbitrum.yml

# Step 3: Deploy HAProxy LBs (all regions)
ansible-playbook -i inventory/arbitrum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml

# Target a specific region
ansible-playbook -i inventory/arbitrum_mainnet_aws_ha_terraform_state.yml playbooks/arbitrum.yml --limit region_us_east_1
ansible-playbook -i inventory/arbitrum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml --limit region_eu_west_1
```

### HA Multi-Region - Avalanche

Same architecture as Ethereum HA but with Avalanche-specific differences:

- **P2P staking port 9651** - required for validator communication
- **HTTP API port 9650** - C-chain RPC at `/ext/bc/C/rpc` (not `/`)
- **Single client type** - `avalanchego` (no EL+CL split)
- **Health check URI** - overridden to `/ext/bc/C/rpc` via `haproxy_health_check_uri` in `group_vars/avalanche/main.yml`
- **Inventory file** - `inventory/avalanche_mainnet_aws_ha_terraform_state.yml`
- **Terraform stack** - `terraform/stacks/aws-ha/avalanche/mainnet/`

**Prerequisites:**
- Terraform HA Avalanche stack deployed
- Certbot email set in `group_vars/all/main.yml`
- Vault files created:
  ```bash
  ansible-vault create inventory/group_vars/haproxy_lb/vault.yml
  # vault_haproxy_api_key: "your-uuid4-api-key"
  # vault_haproxy_stats_password: "your-stats-password"

  ansible-vault create inventory/group_vars/avalanche/vault.yml
  # vault_haproxy_api_key: ""
  # vault_haproxy_stats_password: ""
  ```

```bash
# Step 1: Verify connectivity
ansible -i inventory/avalanche_mainnet_aws_ha_terraform_state.yml all -m ping

# Step 2: Deploy backend Avalanche nodes (all regions)
ansible-playbook -i inventory/avalanche_mainnet_aws_ha_terraform_state.yml playbooks/avalanche.yml

# Step 3: Deploy HAProxy LBs (all regions)
ansible-playbook -i inventory/avalanche_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml

# Target a specific region
ansible-playbook -i inventory/avalanche_mainnet_aws_ha_terraform_state.yml playbooks/avalanche.yml --limit region_us_east_1
ansible-playbook -i inventory/avalanche_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml --limit region_eu_west_1
```

**C-chain RPC via HA domain:**

```bash
DOMAIN="https://rpc.avax.yourdomain.com"
API_KEY="your-api-key"

# C-chain block number (C-chain JSON-RPC at /ext/bc/C/rpc)
curl -s -X POST $DOMAIN/ext/bc/C/rpc \
  -H "Content-Type: application/json" \
  -H "X-API-Key: $API_KEY" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","id":1}'

# HAProxy health endpoint
curl -sk https://<haproxy-eip>/health
```
