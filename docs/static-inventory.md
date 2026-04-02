# Static Inventory Guide

How to deploy blockchain nodes using a static Ansible inventory (without Terraform). Covers Ethereum (Docker and Erigon) and Avalanche (Docker) deployments.

This is useful when:
- The server is not managed by Terraform
- You want to test the Ansible role quickly
- You're migrating an existing manually-deployed node

## Create a Static Inventory File

Create a YAML inventory file in `ansible/inventory/`. The host must be placed in the correct Ansible groups for the role and network-specific variables to apply.

### Required Groups

**Erigon nodes (binary build):**

| Group | Purpose | Required? |
|-------|---------|-----------|
| `erigon` | Targets the Erigon playbook | Yes - all Erigon nodes |
| `network_mainnet` or `network_sepolia` | Network-specific group_vars | Yes - chain selection |
| `platform_latitude`, `platform_aws`, or `platform_ovh` | Platform-specific overrides | Yes - `ansible_user`, firewall |
| `node_archive` | Archive overrides (prune.mode, commitment-history) | Only for archive nodes |

> **Note:** Full nodes do not need a `node_full` group - Erigon defaults to full mode. Only archive nodes need the `node_archive` group to apply `--prune.mode=archive` + `--experimental.commitment-history`.

**Docker nodes (Reth+Lighthouse, Geth+Prysm):**

| Group | Purpose | Required? |
|-------|---------|-----------|
| `ethereum` | Targets the Docker ethereum playbook | Yes - all Docker nodes |
| `network_mainnet` or `network_sepolia` | Network-specific group_vars | Yes - chain selection |
| `platform_latitude`, `platform_aws`, or `platform_ovh` | Platform-specific overrides | Yes - `ansible_user`, firewall |

**Avalanche nodes (AvalancheGo, Docker):**

| Group | Purpose | Required? |
|-------|---------|-----------|
| `avalanche` | Targets the Avalanche playbook | Yes - all Avalanche nodes |
| `network_mainnet` or `network_fuji` | Network-specific group_vars | Yes - network selection |
| `platform_latitude`, `platform_aws`, or `platform_ovh` | Platform-specific overrides | Yes - `ansible_user`, firewall |

Avalanche nodes also require `node_type`, `execution_client: avalanchego`, and `consensus_client: avalanchego` as per-host variables.

**Arbitrum nodes (Nitro + Classic, Docker):**

| Group | Purpose | Required? |
|-------|---------|-----------|
| `arbitrum` | Targets the Arbitrum playbook | Yes - all Arbitrum nodes |
| `network_mainnet` or `network_sepolia` | Network-specific group_vars | Yes - network selection |
| `platform_latitude`, `platform_aws`, or `platform_ovh` | Platform-specific overrides | Yes - `ansible_user`, firewall |

Arbitrum nodes require these **per-host variables**:

| Variable | Values | Purpose |
|----------|--------|---------|
| `execution_client` | `nitro` or `classic` | Selects Docker Compose template (classic = FROZEN pre-Nitro image) |
| `consensus_client` | `nitro` or `classic` | Must match `execution_client` |
| `node_type` | `full` or `archive` | Controls pruning/caching flags |

> Mainnet archive: both `classic` and `archive` (nitro) nodes are required on separate hosts. The nitro archive node is configured with `arbitrum_classic_redirect_url` pointing to the Classic node's IP (Terraform sets this automatically; set it manually in static inventory).

---

Docker nodes also require these **per-host variables**:

| Variable | Values | Purpose |
|----------|--------|---------|
| `execution_client` | `reth` or `geth` | Selects Docker Compose template |
| `consensus_client` | `lighthouse` or `prysm` | Selects Docker Compose template |
| `node_type` | `full` or `archive` | Controls pruning flags |

> **Note:** Only two client pairs are supported: `reth`+`lighthouse` and `geth`+`prysm`. Other combinations will fail validation.

---

## Erigon Examples

### Erigon Full Node - Mainnet (Latitude BM)

```yaml
# ansible/inventory/ethereum_mainnet_hosts.yml
all:
  children:
    erigon:
      hosts:
        mainnet-erigon-full:
          ansible_host: 192.168.1.50
          data_device: /dev/md127
    network_mainnet:
      hosts:
        mainnet-erigon-full: {}
    platform_latitude:
      hosts:
        mainnet-erigon-full: {}
```

No `node_archive` group - Erigon runs in full mode by default.

> **OVH bare metal:** For OVH servers, replace `platform_latitude` with `platform_ovh` in the groups. The same pattern applies to all Latitude BM examples throughout this document - use `platform_ovh` instead of `platform_latitude` and adjust `data_device` as needed for the OVH server's disk layout.

### Erigon Full Node - Mainnet (AWS)

```yaml
# ansible/inventory/ethereum_mainnet_hosts.yml
all:
  children:
    erigon:
      hosts:
        mainnet-erigon-full:
          ansible_host: 54.123.45.67
          data_device: /dev/nvme1n1
    network_mainnet:
      hosts:
        mainnet-erigon-full: {}
    platform_aws:
      hosts:
        mainnet-erigon-full: {}
```

AWS uses `/dev/nvme1n1` (EBS volume). No `platform_latitude` - UFW firewall stays disabled (AWS uses Security Groups).

### Erigon Archive Node - Mainnet (AWS)

```yaml
# ansible/inventory/ethereum_mainnet_manual.yml
all:
  children:
    erigon:
      hosts:
        mainnet-erigon-arch:
          ansible_host: 54.123.45.67
          data_device: /dev/nvme1n1
    node_archive:
      hosts:
        mainnet-erigon-arch: {}
    network_mainnet:
      hosts:
        mainnet-erigon-arch: {}
    platform_aws:
      hosts:
        mainnet-erigon-arch: {}
```

### Erigon Archive Node - Sepolia (Latitude BM)

```yaml
# ansible/inventory/ethereum_sepolia_hosts.yml
all:
  children:
    erigon:
      hosts:
        sepolia-erigon-arch:
          ansible_host: 86.109.2.85
          data_device: /dev/md127
          external_ip: 86.109.2.85  # Optional: set --nat=extip:
    node_archive:
      hosts:
        sepolia-erigon-arch: {}     # Applies --prune.mode=archive + --experimental.commitment-history
    network_sepolia:
      hosts:
        sepolia-erigon-arch: {}
    platform_latitude:
      hosts:
        sepolia-erigon-arch: {}
```

### Erigon Archive Node - Sepolia (AWS)

```yaml
# ansible/inventory/ethereum_sepolia_manual.yml
all:
  children:
    erigon:
      hosts:
        sepolia-erigon-arch:
          ansible_host: 54.200.10.20
          data_device: /dev/nvme1n1
    node_archive:
      hosts:
        sepolia-erigon-arch: {}
    network_sepolia:
      hosts:
        sepolia-erigon-arch: {}
    platform_aws:
      hosts:
        sepolia-erigon-arch: {}
```

### Multiple Erigon Nodes (Full + Archive)

```yaml
# ansible/inventory/multi_node_hosts.yml
all:
  children:
    erigon:
      hosts:
        mainnet-erigon-full:
          ansible_host: 192.168.1.50
          data_device: /dev/md127
        mainnet-erigon-arch:
          ansible_host: 192.168.1.100
          data_device: /dev/md127
        sepolia-erigon-arch:
          ansible_host: 86.109.2.85
          data_device: /dev/md127
    node_archive:
      hosts:
        mainnet-erigon-arch: {}     # Archive mode
        sepolia-erigon-arch: {}     # Archive mode
    network_mainnet:
      hosts:
        mainnet-erigon-full: {}
        mainnet-erigon-arch: {}
    network_sepolia:
      hosts:
        sepolia-erigon-arch: {}
    platform_latitude:
      hosts:
        mainnet-erigon-full: {}
        mainnet-erigon-arch: {}
        sepolia-erigon-arch: {}
```

---

## Docker Examples

### Reth+Lighthouse Archive Node - Mainnet (AWS)

```yaml
# ansible/inventory/ethereum_mainnet_hosts.yml
all:
  children:
    ethereum:
      hosts:
        mainnet-reth-archive:
          ansible_host: 54.123.45.67
          data_device: /dev/nvme1n1
          node_type: archive
          execution_client: reth
          consensus_client: lighthouse
    network_mainnet:
      hosts:
        mainnet-reth-archive: {}
    platform_aws:
      hosts:
        mainnet-reth-archive: {}
```

Archive mode: Reth runs without `--full` flag (stores everything). Lighthouse runs with `--reconstruct-historic-states`.

### Geth+Prysm Full Node - Mainnet (AWS)

```yaml
# ansible/inventory/ethereum_mainnet_hosts.yml
all:
  children:
    ethereum:
      hosts:
        mainnet-geth-full:
          ansible_host: 54.200.10.20
          data_device: /dev/nvme1n1
          node_type: full
          execution_client: geth
          consensus_client: prysm
    network_mainnet:
      hosts:
        mainnet-geth-full: {}
    platform_aws:
      hosts:
        mainnet-geth-full: {}
```

### Reth+Lighthouse Full Node - Sepolia (AWS)

```yaml
# ansible/inventory/ethereum_sepolia_hosts.yml
all:
  children:
    ethereum:
      hosts:
        sepolia-reth-full:
          ansible_host: 54.100.20.30
          data_device: /dev/nvme1n1
          node_type: full
          execution_client: reth
          consensus_client: lighthouse
    network_sepolia:
      hosts:
        sepolia-reth-full: {}
    platform_aws:
      hosts:
        sepolia-reth-full: {}
```

### Geth+Prysm Full Node - Sepolia (Latitude BM)

```yaml
# ansible/inventory/ethereum_sepolia_hosts.yml
all:
  children:
    ethereum:
      hosts:
        sepolia-geth-full:
          ansible_host: 86.109.2.90
          data_device: /dev/md127
          node_type: full
          execution_client: geth
          consensus_client: prysm
    network_sepolia:
      hosts:
        sepolia-geth-full: {}
    platform_latitude:
      hosts:
        sepolia-geth-full: {}
```

### Multiple Docker Nodes (Mixed Clients)

```yaml
# ansible/inventory/ethereum_mainnet_hosts.yml
all:
  children:
    ethereum:
      hosts:
        mainnet-reth-archive:
          ansible_host: 54.123.45.67
          data_device: /dev/nvme1n1
          node_type: archive
          execution_client: reth
          consensus_client: lighthouse
        mainnet-geth-full:
          ansible_host: 54.200.10.20
          data_device: /dev/nvme1n1
          node_type: full
          execution_client: geth
          consensus_client: prysm
    network_mainnet:
      hosts:
        mainnet-reth-archive: {}
        mainnet-geth-full: {}
    platform_aws:
      hosts:
        mainnet-reth-archive: {}
        mainnet-geth-full: {}
```

---

## Avalanche Examples

### AvalancheGo Archive Node - Mainnet (AWS)

```yaml
# ansible/inventory/avalanche_mainnet_hosts.yml
all:
  children:
    avalanche:
      hosts:
        mainnet-avax-archive:
          ansible_host: 54.123.45.67
          data_device: /dev/nvme1n1
          node_type: archive
          execution_client: avalanchego
          consensus_client: avalanchego
    network_mainnet:
      hosts:
        mainnet-avax-archive: {}
    platform_aws:
      hosts:
        mainnet-avax-archive: {}
```

### AvalancheGo Full Node - Mainnet (Latitude BM)

```yaml
# ansible/inventory/avalanche_mainnet_hosts.yml
all:
  children:
    avalanche:
      hosts:
        mainnet-avax-full:
          ansible_host: 192.168.1.50
          data_device: /dev/md127
          node_type: full
          execution_client: avalanchego
          consensus_client: avalanchego
    network_mainnet:
      hosts:
        mainnet-avax-full: {}
    platform_latitude:
      hosts:
        mainnet-avax-full: {}
```

### AvalancheGo Full Node - Fuji (AWS)

```yaml
# ansible/inventory/avalanche_fuji_hosts.yml
all:
  children:
    avalanche:
      hosts:
        fuji-avax-full:
          ansible_host: 54.200.10.20
          data_device: /dev/nvme1n1
          node_type: full
          execution_client: avalanchego
          consensus_client: avalanchego
    network_fuji:
      hosts:
        fuji-avax-full: {}
    platform_aws:
      hosts:
        fuji-avax-full: {}
```

Avalanche nodes require `execution_client: avalanchego` and `consensus_client: avalanchego` as host variables (single client architecture).

---

## Arbitrum Examples

### Nitro Full Node - Mainnet (AWS)

```yaml
# ansible/inventory/arbitrum_mainnet_hosts.yml
all:
  children:
    arbitrum:
      hosts:
        mainnet-arb-full:
          ansible_host: 54.123.45.67
          data_device: /dev/nvme1n1
          node_type: full
          execution_client: nitro
          consensus_client: nitro
    network_mainnet:
      hosts:
        mainnet-arb-full: {}
    platform_aws:
      hosts:
        mainnet-arb-full: {}
```

Full node auto-downloads a pruned snapshot from `snapshot.arbitrum.io` on first start.

### Nitro Archive + Classic Archive - Mainnet (AWS)

Deploy Classic and Nitro archive nodes on separate hosts. Set `arbitrum_classic_redirect_url` on the Nitro archive node pointing to the Classic node's IP:

```yaml
# ansible/inventory/arbitrum_mainnet_hosts.yml
all:
  children:
    arbitrum:
      hosts:
        mainnet-arb-classic:
          ansible_host: 54.100.10.11
          data_device: /dev/nvme1n1
          node_type: archive
          execution_client: classic
          consensus_client: classic
        mainnet-arb-archive:
          ansible_host: 54.100.10.12
          data_device: /dev/nvme1n1
          node_type: archive
          execution_client: nitro
          consensus_client: nitro
          arbitrum_classic_redirect_url: "http://54.100.10.11:8547"  # Classic node IP
    network_mainnet:
      hosts:
        mainnet-arb-classic: {}
        mainnet-arb-archive: {}
    platform_aws:
      hosts:
        mainnet-arb-classic: {}
        mainnet-arb-archive: {}
```

> **Classic snapshots** are available at [snapshot-explorer.arbitrum.io](https://snapshot-explorer.arbitrum.io/) - use these to speed up classic node sync. **Nitro archive** nodes use `--init.latest=archive` to attempt snapshot download; archive snapshots were discontinued May 2024 so the node will fall back to genesis sync. Classic node must be fully synced before the Nitro archive node can serve pre-Nitro history.

### Nitro Archive Node - Sepolia (Latitude BM)

```yaml
# ansible/inventory/arbitrum_sepolia_hosts.yml
all:
  children:
    arbitrum:
      hosts:
        sepolia-arb-archive:
          ansible_host: 86.109.2.85
          data_device: /dev/md127
          node_type: archive
          execution_client: nitro
          consensus_client: nitro
    network_sepolia:
      hosts:
        sepolia-arb-archive: {}
    platform_latitude:
      hosts:
        sepolia-arb-archive: {}
```

### Nitro Full Node - Sepolia (AWS)

```yaml
# ansible/inventory/arbitrum_sepolia_hosts.yml
all:
  children:
    arbitrum:
      hosts:
        sepolia-arb-full:
          ansible_host: 54.200.10.30
          data_device: /dev/nvme1n1
          node_type: full
          execution_client: nitro
          consensus_client: nitro
    network_sepolia:
      hosts:
        sepolia-arb-full: {}
    platform_aws:
      hosts:
        sepolia-arb-full: {}
```

---

## Deploy

All commands run from the `ansible/` directory:

```bash
cd ansible
export ANSIBLE_PRIVATE_KEY_FILE=~/.ssh/your-key.pem
```

**Erigon nodes:**

```bash
# Test connectivity
ansible -i inventory/ethereum_mainnet_hosts.yml all -m ping

# RAID setup (Latitude BM with multiple disks only - skip for AWS and single-disk BM)
ansible-playbook -i inventory/ethereum_mainnet_hosts.yml playbooks/raid.yml

# Deploy Erigon (mainnet)
ansible-playbook -i inventory/ethereum_mainnet_hosts.yml playbooks/erigon.yml

# Deploy Erigon (Sepolia)
ansible-playbook -i inventory/ethereum_sepolia_hosts.yml playbooks/erigon.yml

# Dry run first
ansible-playbook -i inventory/ethereum_mainnet_hosts.yml playbooks/erigon.yml --check --diff

# Deploy specific node
ansible-playbook -i inventory/multi_node_hosts.yml playbooks/erigon.yml --limit mainnet-erigon-full
```

**Docker nodes (Reth+Lighthouse, Geth+Prysm):**

```bash
# Test connectivity
ansible -i inventory/ethereum_mainnet_hosts.yml all -m ping

# RAID setup (Latitude BM with multiple disks only - skip for AWS and single-disk BM)
ansible-playbook -i inventory/ethereum_mainnet_hosts.yml playbooks/raid.yml

# Deploy Docker nodes (mainnet)
ansible-playbook -i inventory/ethereum_mainnet_hosts.yml playbooks/ethereum.yml

# Deploy Docker nodes (Sepolia)
ansible-playbook -i inventory/ethereum_sepolia_hosts.yml playbooks/ethereum.yml

# Dry run first
ansible-playbook -i inventory/ethereum_mainnet_hosts.yml playbooks/ethereum.yml --check --diff

# Deploy specific node
ansible-playbook -i inventory/ethereum_mainnet_hosts.yml playbooks/ethereum.yml --limit mainnet-geth-full
```

**Avalanche nodes:**

```bash
# Test connectivity
ansible -i inventory/avalanche_mainnet_hosts.yml all -m ping

# RAID setup (Latitude BM with multiple disks only - skip for AWS and single-disk BM)
ansible-playbook -i inventory/avalanche_mainnet_hosts.yml playbooks/raid.yml

# Deploy Avalanche (mainnet)
ansible-playbook -i inventory/avalanche_mainnet_hosts.yml playbooks/avalanche.yml

# Deploy Avalanche (Fuji)
ansible-playbook -i inventory/avalanche_fuji_hosts.yml playbooks/avalanche.yml

# Dry run first
ansible-playbook -i inventory/avalanche_mainnet_hosts.yml playbooks/avalanche.yml --check --diff
```

**Arbitrum nodes:**

```bash
# Test connectivity
ansible -i inventory/arbitrum_mainnet_hosts.yml all -m ping

# RAID setup (Latitude BM with multiple disks only - skip for AWS and single-disk BM)
ansible-playbook -i inventory/arbitrum_mainnet_hosts.yml playbooks/raid.yml

# Deploy Arbitrum (mainnet - deploys Classic and Nitro nodes as defined in inventory)
ansible-playbook -i inventory/arbitrum_mainnet_hosts.yml playbooks/arbitrum.yml

# Deploy Arbitrum (Sepolia)
ansible-playbook -i inventory/arbitrum_sepolia_hosts.yml playbooks/arbitrum.yml

# Deploy specific node only
ansible-playbook -i inventory/arbitrum_mainnet_hosts.yml playbooks/arbitrum.yml --limit mainnet-arb-classic
ansible-playbook -i inventory/arbitrum_mainnet_hosts.yml playbooks/arbitrum.yml --limit mainnet-arb-archive

# Dry run first
ansible-playbook -i inventory/arbitrum_mainnet_hosts.yml playbooks/arbitrum.yml --check --diff
```

## How Variables Resolve

### Erigon nodes

Ansible applies group_vars based on group membership. For a host in `erigon` + `node_archive` + `network_sepolia`:

1. `roles/erigon/defaults/main.yml` - role defaults (lowest priority)
2. `group_vars/erigon/main.yml` - base Erigon config (full mode, mainnet chain)
3. `group_vars/network_sepolia/main.yml` - Sepolia overrides (chain, RPC tuning)
4. `group_vars/node_archive/main.yml` - archive overrides (prune.mode, commitment-history)
5. Host vars in inventory file - per-host overrides (highest priority)

Alphabetical group precedence: `node_archive` > `network_sepolia` > `erigon`.

For a **full** node (no `node_archive` group), step 4 is skipped - Erigon uses its native full mode.

### Docker nodes

For a host in `ethereum` + `network_mainnet`:

1. `roles/ethereum/defaults/main.yml` - role defaults (lowest priority)
2. `group_vars/ethereum/main.yml` - client versions, images, ports, RPC config
3. `group_vars/network_mainnet/main.yml` - mainnet network (or `network_sepolia` for Sepolia checkpoint URL)
4. Host vars in inventory file - `execution_client`, `consensus_client`, `node_type` (highest priority)

The `execution_client` + `consensus_client` host vars select the Docker Compose template (`reth-lighthouse.yml.j2` or `geth-prysm.yml.j2`). The `node_type` controls pruning flags.

### Avalanche nodes

For a host in `avalanche` + `network_fuji`:

1. `roles/avalanche/defaults/main.yml` - role defaults (lowest priority)
2. `group_vars/avalanche/main.yml` - base Avalanche config (version, image, ports, C-chain APIs)
3. `group_vars/network_fuji/main.yml` - Fuji overrides (avalanche_network: fuji)
4. Host vars in inventory file - per-host overrides (highest priority)

The `node_type` host var controls archive vs full behavior in the config templates (pruning, indexing, state-sync).

### Arbitrum nodes

For a host in `arbitrum` + `network_mainnet`:

1. `roles/arbitrum/defaults/main.yml` - role defaults (lowest priority)
2. `group_vars/arbitrum/main.yml` - client images, ports, L1 RPC, vault refs
3. `group_vars/network_mainnet/main.yml` - mainnet network (or `network_sepolia` for Sepolia: `arbitrum_network: sepolia`)
4. Host vars in inventory file - `execution_client`, `consensus_client`, `node_type`, `arbitrum_classic_redirect_url` (highest priority)

The `execution_client` host var (`nitro` or `classic`) selects the Docker Compose template branch. The `node_type` controls archive vs full flags.

## Per-Host Overrides

You can override any variable at the host level in the inventory:

**Erigon:**
```yaml
erigon:
  hosts:
    my-node:
      ansible_host: 10.0.0.1
      data_device: /dev/nvme0n1
      external_ip: 203.0.113.10       # --nat=extip:
      erigon_torrent_download_rate: "1000mb"  # Override torrent speed
```

**Docker:**
```yaml
ethereum:
  hosts:
    my-node:
      ansible_host: 10.0.0.1
      data_device: /dev/nvme0n1
      node_type: archive
      execution_client: reth
      consensus_client: lighthouse
      external_ip: 203.0.113.10       # P2P external IP
      checkpoint_sync_url: ""         # Disable checkpoint sync (sync from genesis)
```

**Avalanche:**
```yaml
avalanche:
  hosts:
    my-node:
      ansible_host: 10.0.0.1
      data_device: /dev/nvme0n1
      node_type: archive
      execution_client: avalanchego
      consensus_client: avalanchego
      external_ip: 203.0.113.10       # public-ip in node.json
      avalanche_db_type: leveldb      # Override DB engine (default: pebbledb)
```

**Arbitrum:**
```yaml
arbitrum:
  hosts:
    my-node:
      ansible_host: 10.0.0.1
      data_device: /dev/nvme0n1
      node_type: archive
      execution_client: nitro
      consensus_client: nitro
      arbitrum_classic_redirect_url: "http://10.0.0.2:8547"  # Classic node IP (archive only)
```

## Migrating to Terraform

When ready to manage the server with Terraform:

1. Create a Terraform stack (copy from `terraform/stacks/aws/ethereum/mainnet/` or `terraform/stacks/latitude/ethereum/mainnet/`)
2. Add the server to `nodes.tfvars` with its details (`latitude_id` for BM, instance config for AWS)
3. Run `terraform apply -var-file=nodes.tfvars` to import and generate dynamic inventory
4. Switch from the static inventory file to the auto-generated one
5. Delete the static inventory file
