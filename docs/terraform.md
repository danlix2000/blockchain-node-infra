# Terraform

Infrastructure provisioning for blockchain nodes. Designed for multi-cloud deployments.

> **Deployment guides:**
> - [Single-Node Deployment](#usage) - Deploy individual blockchain nodes on AWS, Latitude BM, or OVH BM
> - [HA Multi-Region Deployment](#ha-multi-region-aws) - Deploy multi-region active-active RPC with Route 53 failover

## Directory Structure

```
terraform/
├── stacks/
│   ├── aws/
│   │   ├── ethereum/
│   │   │   ├── mainnet/              # AWS Ethereum Mainnet
│   │   │   └── sepolia/              # AWS Ethereum Sepolia
│   │   ├── avalanche/
│   │   │   ├── mainnet/              # AWS Avalanche Mainnet
│   │   │   └── fuji/                 # AWS Avalanche Fuji
│   │   └── arbitrum/
│   │       ├── mainnet/              # AWS Arbitrum Mainnet
│   │       └── sepolia/              # AWS Arbitrum Sepolia
│   ├── latitude/
│   │   ├── ethereum/
│   │   │   ├── mainnet/              # Latitude BM Ethereum Mainnet
│   │   │   └── sepolia/              # Latitude BM Ethereum Sepolia
│   │   ├── avalanche/
│   │   │   ├── mainnet/              # Latitude BM Avalanche Mainnet
│   │   │   └── fuji/                 # Latitude BM Avalanche Fuji
│   │   └── arbitrum/
│   │       ├── mainnet/              # Latitude BM Arbitrum Mainnet
│   │       └── sepolia/              # Latitude BM Arbitrum Sepolia
│   ├── ovh/
│   │   ├── ethereum/
│   │   │   ├── mainnet/              # OVH BM Ethereum Mainnet
│   │   │   └── sepolia/              # OVH BM Ethereum Sepolia
│   │   ├── avalanche/
│   │   │   ├── mainnet/              # OVH BM Avalanche Mainnet
│   │   │   └── fuji/                 # OVH BM Avalanche Fuji
│   │   └── arbitrum/
│   │       ├── mainnet/              # OVH BM Arbitrum Mainnet
│   │       └── sepolia/              # OVH BM Arbitrum Sepolia
│   └── aws-ha/
│       ├── ethereum/
│       │   └── mainnet/              # HA Multi-Region Ethereum Mainnet
│       ├── arbitrum/
│       │   └── mainnet/              # HA Multi-Region Arbitrum Mainnet
│       └── avalanche/
│           └── mainnet/              # HA Multi-Region Avalanche Mainnet
└── modules/
    ├── network/                      # AWS VPC, subnets, security groups
    ├── compute/                      # AWS EC2, EBS, EIP
    ├── compute-haproxy/              # AWS EC2 for HAProxy LB (no data EBS)
    ├── compute-latitude/             # Latitude bare metal servers
    ├── compute-ovh/                  # OVH dedicated servers
    ├── vrack-ovh/                    # OVH vRack private networking
    ├── ha-region/                    # HA per-region composition (Ethereum)
    ├── ha-region-arb/                # HA per-region composition (Arbitrum)
    ├── ha-region-avax/               # HA per-region composition (Avalanche)
    └── ha-dns/                       # Route 53 latency routing + health checks
```

### Directory Naming Convention

| Path | Description |
|------|-------------|
| `stacks/{platform}/{chain}/{network}/` | Platform + chain + network stack |

Each network has isolated Terraform state - deploying Sepolia won't affect Mainnet.

## Multi-Chain Architecture

Each chain has its own Terraform root with **isolated state**:

| Benefit | Description |
|---------|-------------|
| **Isolation** | Each chain has separate state - no blast radius |
| **Independent** | Deploy Ethereum without affecting Arbitrum |
| **Scalable** | Add new chains by copying template |
| **Team-friendly** | Different teams can own different chains |

## Modules

### Network Module

Creates the VPC infrastructure:

| Resource | Description |
|----------|-------------|
| VPC | Main VPC with DNS support |
| Subnet | Public subnet with IGW route for node deployment |
| Internet Gateway | Internet access |
| Security Groups | SSH (VPN whitelist), per-client P2P (execution, erigon, lighthouse, prysm, avalanche), HAProxy (80/443 public) |

### Compute Module (AWS)

Creates AWS compute resources:

| Resource | Description |
|----------|-------------|
| EC2 Instance | Ubuntu 24.04, EBS-optimized, IMDSv2 required |
| EBS Volume | Encrypted data volume for blockchain data |
| Volume Attachment | Attaches data volume to instance |
| Elastic IP | Optional - stable public endpoint |
| IAM Instance Profile | Route 53 access for Certbot DNS-01 (HAProxy TLS), scoped to `route53_zone_id` when set |

### Compute-Latitude Module (Bare Metal)

Imports pre-ordered Latitude.sh bare metal servers into Terraform state:

| Resource | Description |
|----------|-------------|
| latitudesh_server | Pre-ordered bare metal server (imported via `latitude_id`) |

**Workflow:**
1. Order servers on Latitude.sh dashboard (select plan, site, Ubuntu 24.04 - **no RAID**, Ansible handles RAID setup)
2. Copy each server's ID (`sv_xxx`) into `nodes.tfvars` as `latitude_id`
3. `terraform apply` imports existing servers and creates Ansible inventory

Key differences from AWS:
- Servers are **pre-ordered** on dashboard, not created by Terraform
- No VPC, subnets, or security groups (direct public IPs)
- No EBS volumes (local NVMe/SATA drives with RAID-0 for performance)
- `lifecycle { ignore_changes = [ssh_keys] }` prevents SSH key changes from triggering reinstall

**OS Reinstall:** To reinstall the OS on a Latitude server, change `operating_system` in `nodes.tfvars` (e.g., to a different Ubuntu version) and run `terraform apply`. The provider's `allow_reinstall` defaults to `true`, so Terraform will trigger the reinstall. **Warning: this is destructive - all data on the server will be wiped.**

Provider: `latitudesh/latitudesh` ~> 2.5.0
Auth: `export LATITUDESH_AUTH_TOKEN="your-token"`

### Compute-OVH Module (Bare Metal)

Imports pre-ordered OVH dedicated servers into Terraform state:

| Resource | Description |
|----------|-------------|
| `ovh_dedicated_server` | Pre-ordered dedicated server (imported via `service_name`) |
| `ovh_dedicated_server_reinstall_task` | OS reinstall with partitioning (controlled by `skip_reinstall`) |

**Workflow:**
1. Order dedicated servers on OVH console
2. Copy each server's service name (`nsXXXXXXX.ip-XX-XX-XX.net`) into `nodes.tfvars`
3. Set `skip_reinstall = false` for initial OS install
4. `terraform apply` installs OS, sets hostname + SSH key, creates Ansible inventory
5. Set `skip_reinstall = true`, then `terraform apply` again (prevents accidental re-wipe)

Key differences from Latitude:
- Uses `service_name` (nsXXX.ip-XX-XX-XX.net) instead of `latitude_id` (sv_xxx)
- OS reinstall via `ovh_dedicated_server_reinstall_task` with per-model storage configs
- Storage partitioning defined per server model (scale-a1..a4, adv-1..4)
- `skip_reinstall` flag controls whether OS is reinstalled (destructive operation)
- No `project_id` variable (OVH uses environment variable auth)

Provider: `ovh/ovh` ~> 2.8.0
Auth:
```bash
export OVH_ENDPOINT="ovh-us"                        # or ovh-eu, ovh-ca
export OVH_APPLICATION_KEY="your-application-key"
export OVH_APPLICATION_SECRET="your-application-secret"
export OVH_CONSUMER_KEY="your-consumer-key"
```

### vRack-OVH Module (Private Networking)

Optional Layer 2 private networking between OVH dedicated servers:

| Resource | Description |
|----------|-------------|
| `ovh_vrack` | vRack instance (cart-based pricing) |
| `ovh_vrack_dedicated_server_interface` | Attaches servers to vRack via VNI |
| `ovh_vrack_ip` | Attaches additional IP blocks to vRack |

Provider: `ovh/ovh` ~> 2.8.0

### Compute-HAProxy Module

Lightweight EC2 module for dedicated HAProxy LB instances (used by HA setup):

| Resource | Description |
|----------|-------------|
| EC2 Instance | Ubuntu 24.04, root volume only (no data EBS) |
| Elastic IP | Always assigned (Route 53 needs stable IPs) |
| IAM Instance Profile | Route 53 access for Certbot DNS-01 |

### HA Region Module

Per-region composition that wraps network + compute + compute-haproxy. Three chain-specific variants:

**`ha-region` (Ethereum):**

| Component | Description |
|-----------|-------------|
| Network | VPC with `enable_internal_rpc = true` (ports 8545/8546 from VPC CIDR) |
| Compute | Backend blockchain nodes (public subnet, P2P SGs, internal RPC SG) |
| Compute-HAProxy | HAProxy LB instances (SSH + HAProxy SGs, always EIP) |
| Ansible Hosts | `ansible_host` resources for backends + HAProxy with region groups |

**`ha-region-arb` (Arbitrum):**

| Component | Description |
|-----------|-------------|
| Network | VPC with `enable_internal_rpc = false` (custom SG created for port 8547) |
| Compute | Backend Nitro nodes (no P2P SG - L2 syncs from sequencer, internal RPC 8547) |
| Compute-HAProxy | HAProxy LB instances (SSH + HAProxy SGs, always EIP) |
| Ansible Hosts | `ansible_host` resources; groups include `execution_nitro`, `consensus_nitro` |

**`ha-region-avax` (Avalanche):**

| Component | Description |
|-----------|-------------|
| Network | VPC with `enable_internal_rpc = false` (custom SG created for port 9650) |
| Compute | Backend AvalancheGo nodes (P2P staking SG 9651, internal RPC 9650) |
| Compute-HAProxy | HAProxy LB instances (SSH + HAProxy SGs, always EIP) |
| Ansible Hosts | `ansible_host` resources; groups include `execution_avalanchego`, `consensus_avalanchego` |

### HA DNS Module

Route 53 health checks + latency-based routing:

| Resource | Description |
|----------|-------------|
| Health Check | HTTPS `:443 /health` per HAProxy EIP (30s interval, 3 failure threshold) |
| A Record | Latency routing policy per endpoint, TTL 60, attached health check |

Route 53 returns the nearest healthy HAProxy to the client. If all HAProxies in a region fail, traffic routes to the other region.

## Remote State (HCP Terraform)

Use [HCP Terraform](https://app.terraform.io) (Terraform Cloud) for state management. Recommended for multi-cloud deployments.

### Setup HCP Terraform

1. Create account at [app.terraform.io](https://app.terraform.io)

2. Create organization and workspace

3. Generate API token: User Settings > Tokens > Create API token

4. Authenticate (choose one):

```bash
# Option A: Export API token (recommended for CI/CD)
export TF_TOKEN_app_terraform_io="your-api-token"

# Option B: Interactive login
terraform login
```

5. Configure backend:

```bash
cd terraform/stacks/aws/ethereum/mainnet
cp cloud.tf.example cloud.tf
# Edit cloud.tf with your organization and workspace
```

6. Initialize:

```bash
terraform init
```

### AWS Credentials

This repo uses **local execution** mode - Terraform runs on your machine, TF Cloud stores state only.

Set execution mode in TF Cloud: **Workspace > Settings > General > Execution Mode > Local**

Configure AWS credentials locally:

```bash
# Option A: Use AWS CLI profile (recommended)
aws configure

# Option B: Export credentials
export AWS_ACCESS_KEY_ID="AKIA..."
export AWS_SECRET_ACCESS_KEY="..."
export AWS_REGION="us-east-1"
```

Verify credentials:

```bash
aws sts get-caller-identity
```

### Latitude.sh Credentials

For bare metal deployments on Latitude.sh:

```bash
# Latitude API token (from dashboard: Account > API Keys)
export LATITUDESH_AUTH_TOKEN="your-latitude-api-token"

# AWS credentials are also required for Route 53 DNS records and Certbot DNS-01 validation.
# Export AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY (see AWS Credentials above).
```

Setup:
1. Create a project in the Latitude.sh dashboard
2. Order bare metal servers (select plan, site, Ubuntu 24.04 - no RAID, Ansible handles it)
3. Add your SSH key under Account > SSH Keys (note the key ID)
4. Copy the project ID and server IDs (`sv_xxx`) from the dashboard
5. Set `project_id` and `ssh_key_ids` in `terraform.tfvars`
6. Set `latitude_id` for each server in `nodes.tfvars`

### OVH Credentials

For bare metal deployments on OVH:

```bash
# OVH API credentials (create at https://api.ovh.com/createToken/)
export OVH_ENDPOINT="ovh-us"                        # or ovh-eu, ovh-ca
export OVH_APPLICATION_KEY="your-application-key"
export OVH_APPLICATION_SECRET="your-application-secret"
export OVH_CONSUMER_KEY="your-consumer-key"

# AWS credentials are also required for Route 53 DNS records and Certbot DNS-01 validation.
# Export AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY (see AWS Credentials above).
```

Setup:
1. Create API credentials at [https://api.ovh.com/createToken/](https://api.ovh.com/createToken/)
2. Order dedicated servers on OVH console
3. Copy each server's service name (`nsXXXXXXX.ip-XX-XX-XX.net`) from the dashboard
4. Set `ssh_public_key` and `service_name` + `server_model` for each server in `nodes.tfvars`
5. Set `skip_reinstall = false` for initial OS install (destructive), then `true`

## Configuration

### Required Variables

| Variable | Description |
|----------|-------------|
| `key_name` | EC2 key pair name (create in AWS Console) |
| `allowed_ssh_cidrs` | VPN/office IP CIDRs for SSH access |
| `nodes` | Map of nodes to deploy (see below) |

### Node Configuration

Define all nodes in `nodes.tfvars` (single source of truth):

```hcl
nodes = {
  full = {
    role                   = "ethereum"
    node_type              = "full"
    execution_client       = "geth"
    consensus_client       = "prysm"
    instance_type          = "m7i.2xlarge"   # 8 vCPU, 32GB RAM
    root_volume_size_gb    = 100
    data_volume_size_gb    = 2000            # 2TB for full node
    data_volume_iops       = 6000
    data_volume_throughput = 250
  }
  archive = {
    role                   = "ethereum"
    node_type              = "archive"
    execution_client       = "reth"
    consensus_client       = "lighthouse"
    instance_type          = "m7i.4xlarge"   # 16 vCPU, 64GB RAM
    root_volume_size_gb    = 100
    data_volume_size_gb    = 5000            # 5TB for archive
    data_volume_iops       = 10000
    data_volume_throughput = 500
  }
}
```

**Erigon nodes** use `role = "erigon"` for binary build (no Docker). Erigon defaults to full mode. For archive, set `node_type = "archive"` which applies `group_vars/node_archive/` overrides (`--prune.mode=archive` + `--experimental.commitment-history`):

```hcl
nodes = {
  # Erigon full node (default mode - no --prune.mode flag)
  erigon-full = {
    role                   = "erigon"     # Binary build (Ansible playbooks/erigon.yml)
    node_type              = "full"
    execution_client       = "erigon"
    consensus_client       = "caplin"     # Built-in CL (no separate beacon node)
    instance_type          = "m7i.2xlarge"
    root_volume_size_gb    = 100
    data_volume_size_gb    = 2000
    data_volume_iops       = 6000
    data_volume_throughput = 250
  }

  # Erigon archive node (--prune.mode=archive via group_vars/node_archive/)
  erigon-arch = {
    role                   = "erigon"
    node_type              = "archive"    # Applies group_vars/node_archive/ overrides
    execution_client       = "erigon"
    consensus_client       = "caplin"
    instance_type          = "m7i.4xlarge"
    root_volume_size_gb    = 100
    data_volume_size_gb    = 3000
    data_volume_iops       = 10000
    data_volume_throughput = 500
  }
}
```

**Avalanche nodes** use `role = "avalanche"` for Docker deployment (AvalancheGo single client). Both `execution_client` and `consensus_client` are set to `"avalanchego"`:

```hcl
nodes = {
  full = {
    role                   = "avalanche"
    node_type              = "full"
    execution_client       = "avalanchego"
    consensus_client       = "avalanchego"
    instance_type          = "m7i.2xlarge"   # 8 vCPU, 32GB RAM
    root_volume_size_gb    = 100
    data_volume_size_gb    = 2000            # ~500GB (Feb 2026) + growth
    data_volume_iops       = 6000
    data_volume_throughput = 250
  }
  archive = {
    role                   = "avalanche"
    node_type              = "archive"
    execution_client       = "avalanchego"
    consensus_client       = "avalanchego"
    instance_type          = "m7i.4xlarge"   # 16 vCPU, 64GB RAM
    root_volume_size_gb    = 100
    data_volume_size_gb    = 16000           # ~13.5TB (Feb 2026) + growth
    data_volume_iops       = 10000
    data_volume_throughput = 500
  }
}
```

**Arbitrum nodes** use `role = "arbitrum"` for Docker deployment. Mainnet requires both `classic` (FROZEN, pre-Nitro history) and `archive`/`full` (Nitro). Terraform auto-wires `arbitrum_classic_redirect_url` on the Nitro archive node pointing to the Classic node's IP when both are in the same stack. If the classic node is external, set `classic_redirect_url` on the archive node:

```hcl
nodes = {
  # Classic archive - FROZEN image, handles pre-Nitro blocks 1-~22.2M
  classic = {
    role             = "arbitrum"
    node_type        = "archive"
    execution_client = "classic"
    consensus_client = "classic"
    instance_type          = "m7i.xlarge"   # 4 vCPU, 16 GB
    root_volume_size_gb    = 100
    data_volume_size_gb    = 2000           # ~700 GB (Feb 2026)
    data_volume_iops       = 6000
    data_volume_throughput = 250
    associate_eip          = true
  }

  # Nitro archive - post-Nitro history, redirects old queries to classic
  archive = {
    role             = "arbitrum"
    node_type        = "archive"
    execution_client = "nitro"
    consensus_client = "nitro"
    instance_type          = "m7i.8xlarge"  # 32 vCPU, 128 GB
    root_volume_size_gb    = 100
    data_volume_size_gb    = 50000          # ~37 TB (Feb 2026)
    data_volume_iops       = 16000
    data_volume_throughput = 1000
    associate_eip          = true
    # classic_redirect_url = "http://<classic-ip>:8547"  # Only if classic is external
  }

  # Nitro full - pruned node, auto-downloads snapshot
  full = {
    role             = "arbitrum"
    node_type        = "full"
    execution_client = "nitro"
    consensus_client = "nitro"
    instance_type          = "m7i.2xlarge"  # 8 vCPU, 32 GB
    root_volume_size_gb    = 100
    data_volume_size_gb    = 5000           # ~2.1 TB (Feb 2026)
    data_volume_iops       = 6000
    data_volume_throughput = 250
    associate_eip          = true
  }
}
```

> Arbitrum nodes do not use P2P security groups (L2 syncs from sequencer feed). Only `ssh` and `haproxy` SGs are assigned.

**Client selection** is explicit per node. Defaults can be inferred from `node_type` if omitted.

| Node Attribute | Required | Default | Description |
|---------------|----------|---------|-------------|
| `role` | No | chain | Ansible role group (`ethereum` for Docker, `erigon` for binary) |
| `node_type` | No | derived | `full` or `archive` |
| `execution_client` | No | derived | `geth`, `reth`, `erigon` |
| `consensus_client` | No | derived | `lighthouse`, `prysm`, `caplin` |
| `instance_type` | Yes | - | EC2 instance type |
| `root_volume_size_gb` | Yes | - | Root volume size |
| `data_volume_size_gb` | Yes | - | Data volume size |
| `data_volume_type` | No | gp3 | EBS volume type |
| `data_volume_iops` | No | 3000 | IOPS for gp3 |
| `data_volume_throughput` | No | 125 | Throughput MB/s for gp3 |
| `subnet_index` | No | 0 | Index of subnet |
| `associate_eip` | No | false | Attach Elastic IP for stable endpoint |
| `domain` | No | empty | FQDN for Route 53 A record + HAProxy TLS. Required when HAProxy is enabled (default). Set domain or disable HAProxy (`haproxy_enabled: false` in group_vars). |

### Optional Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `aws_region` | us-east-1 | AWS region |
| `project_name` | blockchain | Resource name prefix |
| `route53_zone_id` | empty | Route 53 hosted zone ID (required if any node has a `domain`) |

See `terraform.tfvars.example` for all variables.

### P2P Security Groups

P2P ports are managed as per-client security groups. Each node receives only the SGs matching its `execution_client` and `consensus_client`:

| Security Group | Ports | Clients |
|----------------|-------|---------|
| `p2p-execution` | 30303/tcp, 30303/udp | All Ethereum EL (geth, reth, erigon) |
| `p2p-erigon` | 30304/tcp+udp, 42069/tcp+udp, 4000/udp, 4001/tcp | erigon+caplin |
| `p2p-lighthouse` | 9000/tcp, 9000/udp, 9001/udp | lighthouse |
| `p2p-prysm` | 13000/tcp, 12000/udp | prysm |
| `p2p-avalanche` | 9651/tcp, 9651/udp | avalanchego |

Example SG assignment:
- **geth + prysm** node: `ssh`, `haproxy`, `p2p-execution`, `p2p-prysm`
- **reth + lighthouse** node: `ssh`, `haproxy`, `p2p-execution`, `p2p-lighthouse`
- **erigon + caplin** node: `ssh`, `haproxy`, `p2p-execution`, `p2p-erigon`
- **avalanchego** node: `ssh`, `haproxy`, `p2p-avalanche`

Use `p2p_allowed_cidrs` to restrict source CIDRs (default: `0.0.0.0/0`).

## Ansible Inventory (Auto-Generated)

Terraform automatically generates the Ansible inventory plugin configuration at `ansible/inventory/`. This file tells Ansible how to read `ansible_host` resources from Terraform state.

**How it works:**
1. Terraform registers hosts in state via the `ansible_host` resource
2. `terraform apply` generates `ansible/inventory/{chain}_{network}_{platform}_terraform_state.yml`
3. Ansible reads hosts at runtime using the `cloud.terraform.terraform_provider` plugin (runs `terraform show` locally)

```bash
# Requires: terraform login (or TF_TOKEN_app_terraform_io)
cd ansible
ansible-inventory -i inventory/ethereum_mainnet_aws_terraform_state.yml --list
ansible-inventory -i inventory/ethereum_sepolia_latitude_terraform_state.yml --list
```

Auto-generated inventory files:
- `ethereum_mainnet_aws_terraform_state.yml`
- `ethereum_mainnet_latitude_terraform_state.yml`
- `ethereum_sepolia_aws_terraform_state.yml`
- `ethereum_sepolia_latitude_terraform_state.yml`
- `avalanche_mainnet_aws_terraform_state.yml`
- `avalanche_mainnet_latitude_terraform_state.yml`
- `avalanche_fuji_aws_terraform_state.yml`
- `avalanche_fuji_latitude_terraform_state.yml`
- `arbitrum_mainnet_aws_terraform_state.yml`
- `arbitrum_mainnet_latitude_terraform_state.yml`
- `arbitrum_mainnet_ovh_terraform_state.yml`
- `arbitrum_sepolia_aws_terraform_state.yml`
- `arbitrum_sepolia_latitude_terraform_state.yml`
- `arbitrum_sepolia_ovh_terraform_state.yml`
- `ethereum_mainnet_ovh_terraform_state.yml`
- `ethereum_sepolia_ovh_terraform_state.yml`
- `avalanche_mainnet_ovh_terraform_state.yml`
- `avalanche_fuji_ovh_terraform_state.yml`
- `ethereum_mainnet_aws_ha_terraform_state.yml` (HA multi-region Ethereum)
- `arbitrum_mainnet_aws_ha_terraform_state.yml` (HA multi-region Arbitrum)
- `avalanche_mainnet_aws_ha_terraform_state.yml` (HA multi-region Avalanche)

The inventory includes host variables and groups (chain, network, node type, clients) so you can target:

```bash
# Docker nodes (Reth+Lighthouse, Geth+Prysm)
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/ethereum.yml --limit node_archive

# Erigon nodes (Erigon+Caplin, binary build)
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/erigon.yml --limit node_archive

# Sepolia Erigon nodes (Erigon+Caplin)
ansible-playbook -i inventory/ethereum_sepolia_latitude_terraform_state.yml playbooks/erigon.yml --limit node_archive
```

## Usage

This section covers **single-node deployment** on AWS, Latitude BM, and OVH BM. For multi-region HA with Route 53 failover, see [HA Multi-Region (AWS)](#ha-multi-region-aws).

### Setup (Per Chain)

```bash
cd terraform/stacks/aws/ethereum/mainnet

# Configure HCP Terraform backend
cp cloud.tf.example cloud.tf

# Configure base variables
cp terraform.tfvars.example terraform.tfvars

# Configure node definitions
cp nodes.tfvars.example nodes.tfvars

# Initialize
terraform init
```

### Deploy Nodes

```bash
# Preview changes (recommended before apply)
terraform plan -var-file=nodes.tfvars

# Deploy all nodes defined in nodes.tfvars
# (also auto-generates ansible/inventory/ config file)
terraform apply -var-file=nodes.tfvars

# To add/remove nodes: edit nodes.tfvars, then re-apply
```

### Sepolia Testnet

Sepolia stacks are already provided for all platforms:

```bash
# AWS Sepolia
cd terraform/stacks/aws/ethereum/sepolia
cp cloud.tf.example cloud.tf
cp nodes.tfvars.example nodes.tfvars
terraform init && terraform apply -var-file=nodes.tfvars
# -> generates ansible/inventory/ethereum_sepolia_aws_terraform_state.yml

# Latitude Sepolia
cd terraform/stacks/latitude/ethereum/sepolia
cp cloud.tf.example cloud.tf
cp nodes.tfvars.example nodes.tfvars
terraform init && terraform apply -var-file=nodes.tfvars
# -> generates ansible/inventory/ethereum_sepolia_latitude_terraform_state.yml

# OVH Sepolia
cd terraform/stacks/ovh/ethereum/sepolia
cp cloud.tf.example cloud.tf
cp nodes.tfvars.example nodes.tfvars
terraform init && terraform apply -var-file=nodes.tfvars
# -> generates ansible/inventory/ethereum_sepolia_ovh_terraform_state.yml
```

Each network has isolated Terraform state - deploying Sepolia won't affect Mainnet.

### Adding a New Network

```bash
# Copy from existing network (e.g., adding holesky)
cp -r terraform/stacks/aws/ethereum/mainnet terraform/stacks/aws/ethereum/holesky

# Update variables
cd terraform/stacks/aws/ethereum/holesky
# Edit terraform.tfvars: set network = "holesky"
# Edit cloud.tf: create new workspace for holesky state
```

### Adding a New Chain

```bash
# Copy Ethereum template for a new chain
cp -r terraform/stacks/aws/ethereum terraform/stacks/aws/arbitrum

# Update variables for Arbitrum
cd terraform/stacks/aws/arbitrum/mainnet
# Edit terraform.tfvars, update project_name, chain, etc.
# terraform apply will auto-generate ansible/inventory/arbitrum_mainnet_aws_terraform_state.yml
```

### Deploying Specific Nodes

Use `-target` to provision specific nodes without affecting others:

```bash
# Deploy only the full node
terraform apply -var-file=nodes.tfvars -target='module.compute["full"]'

# Deploy only the archive node
terraform apply -var-file=nodes.tfvars -target='module.compute["archive"]'

# Deploy multiple specific nodes
terraform apply -var-file=nodes.tfvars \
  -target='module.compute["full"]' \
  -target='module.compute["archive"]'

# Plan for specific node
terraform plan -var-file=nodes.tfvars -target='module.compute["full"]'
```

After Terraform provisions the infrastructure, use Ansible to configure and deploy services.

> **HAProxy (TLS + API key):** If deploying with HAProxy, create the Ansible vault files **before** running playbooks. See [Ansible Vault Setup](ansible.md#ansible-vault-setup). Without vault files, HAProxy deploys without API key protection.

Match the playbook to the `role` in your `nodes.tfvars`:

| `role` in nodes.tfvars | Playbook | Clients |
|------------------------|----------|---------|
| `ethereum` | `playbooks/ethereum.yml` | Docker: Geth+Prysm, Reth+Lighthouse |
| `erigon` | `playbooks/erigon.yml` | Binary: Erigon+Caplin |
| `avalanche` | `playbooks/avalanche.yml` | Docker: AvalancheGo |

> **Working directory:** Ansible commands must be run from the `ansible/` directory (the inventory plugin resolves Terraform state paths relative to this directory).

```bash
cd ansible
export TF_TOKEN_app_terraform_io="your-api-token"
export ANSIBLE_PRIVATE_KEY_FILE=~/.ssh/your-key.pem
```

**Single role** (all nodes use the same playbook):

```bash
# All Docker nodes - AWS Mainnet
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/ethereum.yml

# All Erigon nodes - AWS Mainnet
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/erigon.yml
```

**Mixed roles** (e.g., Ethereum full node + Erigon archive node in the same inventory):

```bash
# Run each playbook separately with --limit
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/ethereum.yml --limit node_full
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/erigon.yml --limit node_archive
```

**Specific node only:**

```bash
# Docker full node only
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/ethereum.yml --limit node_full

# Erigon archive node only (AWS)
ansible-playbook -i inventory/ethereum_mainnet_aws_terraform_state.yml playbooks/erigon.yml --limit node_archive

# Erigon full node only (Latitude BM)
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/erigon.yml --limit node_full
```

**Latitude BM** (RAID-0 first, then node playbook):

```bash
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/raid.yml
ansible-playbook -i inventory/ethereum_mainnet_latitude_terraform_state.yml playbooks/erigon.yml
```

**Sepolia:**

```bash
# AWS Sepolia
ansible-playbook -i inventory/ethereum_sepolia_aws_terraform_state.yml playbooks/erigon.yml

# Latitude BM Sepolia
ansible-playbook -i inventory/ethereum_sepolia_latitude_terraform_state.yml playbooks/erigon.yml
```

For the full list of deployment scenarios, see the [Ansible Deployment Scenarios](ansible.md#deployment-scenarios).

> **Looking for HA multi-region?** See [HA Multi-Region (AWS)](#ha-multi-region-aws) for deploying across multiple AWS regions with Route 53 failover.

### Other Commands

```bash
# Preview changes
terraform plan -var-file=nodes.tfvars

# View outputs
terraform output

# Destroy all nodes
terraform destroy -var-file=nodes.tfvars

# To remove a specific node: remove it from nodes.tfvars, then apply
```

## Outputs

| Output | Description |
|--------|-------------|
| `vpc_id` | VPC ID |
| `instance_info` | EC2 instance details |
| `instance_ids` | EC2 instance IDs |
| `ansible_inventory_file` | Path to auto-generated Ansible inventory file |
| `dns_records` | Route 53 A records (FQDN + IP) for nodes with domains |

## DNS (Route 53 A Records)

Terraform can automatically create Route 53 A records pointing domain names to node IPs. This is required for HAProxy TLS termination - Certbot issues certs for the domain, and clients resolve the domain to reach the node.

### Setup

1. Set `route53_zone_id` in `terraform.tfvars`:
   ```hcl
   route53_zone_id = "Z0123456789ABCDEFGHIJ"
   ```
   Find your zone ID:
   ```bash
   aws route53 list-hosted-zones --query 'HostedZones[*].[Name,Id]' --output table
   ```
   If any node has `domain` set and `route53_zone_id` is empty, Terraform fails with a validation check.

2. Add `domain` to nodes in `nodes.tfvars`:
   ```hcl
   nodes = {
     full = {
       ...
       associate_eip = true
       domain        = "full.rpc.eth.example.com"
     }
   }
   ```

3. Apply:
   ```bash
   terraform apply -var-file=nodes.tfvars
   ```

### How It Works

- A records are only created for nodes with a non-empty `domain` field
- Points to `effective_public_ip` (EIP if attached, else dynamic public IP)
- TTL is 300 seconds (5 minutes)
- The domain is passed to Ansible as `haproxy_domain` host variable, overriding the global default from `group_vars/all/main.yml`
- Nodes without `domain` set do not get a Route 53 record

### Recommendations

- Use `associate_eip = true` for nodes with domains (EIPs persist across instance stop/start)
- Without an EIP, the A record updates automatically on `terraform apply` when the instance gets a new IP, but there is a brief DNS stale window (limited by the 300s TTL)

### Bare Metal DNS (Latitude/OVH)

Bare metal stacks support **automatic Route 53 A record creation** - the same as AWS stacks. Set `route53_zone_id` in `terraform.tfvars` and add `domain` to your node in `nodes.tfvars`:

1. Set `route53_zone_id` in `terraform.tfvars`:
   ```hcl
   route53_zone_id = "Z0123456789ABCDEFGHIJ"
   ```

2. Add `domain` to your node in `nodes.tfvars`:
   ```hcl
   full = {
     ...
     domain = "full.rpc.arb.example.com"
   }
   ```

3. Run `terraform apply` - creates the A record and passes `haproxy_domain` to Ansible:
   ```bash
   terraform apply -var-file=nodes.tfvars
   cd ../../../../../ansible
   ansible-playbook -i inventory/<chain>_<network>_ovh_terraform_state.yml playbooks/<chain>.yml --tags haproxy
   ```

> **AWS credentials required:** Bare metal stacks use the AWS provider solely for Route 53. Set `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` env vars (or configure in TFC workspace variables) - the same credentials used for Certbot in Ansible vault.

> **Without Route 53:** If you use a different DNS provider (Cloudflare, etc.), skip `route53_zone_id` and create the A record manually. Terraform will still pass `haproxy_domain` to Ansible. Certbot uses DNS-01 (Route 53 TXT record), so it still requires the AWS credentials in vault regardless of where the A record lives.

## Security Considerations

1. **VPN access**: SSH restricted to VPN/office IP ranges only
2. **IMDSv2**: Instance metadata requires tokens
3. **Security groups**: Per-client P2P SGs (each node gets only ports for its clients), SSH from VPN, HAProxy 80/443 from internet
4. **SSH keys**: Create key pair in AWS Console, never commit private keys
5. **IAM instance profile**: Scoped to Route 53 only (Certbot DNS-01 for HAProxy TLS certificates), narrowed to the configured hosted zone when `route53_zone_id` is set

### SSH Key Management

1. Create key pair in AWS EC2 Console or CLI:
   ```bash
   aws ec2 create-key-pair --key-name blockchain-prod --query 'KeyMaterial' --output text > ~/.ssh/blockchain-prod.pem
   chmod 400 ~/.ssh/blockchain-prod.pem
   ```

2. Reference key name in `terraform.tfvars`:
   ```hcl
   key_name = "blockchain-prod"
   ```

3. Use SSH agent or set Ansible key via environment:
   ```bash
   export ANSIBLE_PRIVATE_KEY_FILE="~/.ssh/blockchain-prod.pem"
   ```

---

## HA Multi-Region (AWS)

This section covers the **HA multi-region architecture** - a separate deployment model from the single-node stacks described above. The single-node stacks (`aws/`, `latitude/`, `ovh/`) remain unchanged and are fully independent.

The HA stack deploys a multi-region active-active architecture with automatic failover. A single `terraform apply` provisions all regions, HAProxy LBs, and Route 53 DNS in one Terraform state.

### Architecture

```
Client -> rpc.eth.example.com (Route 53 latency-based routing)
               |
      +--------+--------+
      |                  |
   us-east-1          eu-west-1
      |                  |
   HAProxy-1 (EIP)    HAProxy-1 (EIP)   <- HTTPS /health checked by Route 53
   HAProxy-2 (EIP)    HAProxy-2 (EIP)
      |                  |
   Node-1 (AZ-a)      Node-1 (AZ-a)    <- Backend nodes (private RPC via VPC)
   Node-2 (AZ-b)      Node-2 (AZ-b)
```

**How failover works:**
- Route 53 creates one latency-based A record per region containing all HAProxy IPs in that region
- Per-endpoint HTTPS health checks hit `/health` on port 443 for each HAProxy EIP
- Per-region calculated health checks aggregate the endpoint checks (healthy if ANY HAProxy in the region is healthy)
- Route 53 returns the nearest healthy region's HAProxy IPs to the client
- If all HAProxies in a region fail health checks, Route 53 automatically routes clients to the other region

**Key design decisions:**
- **No NLB** - Route 53 routes directly to HAProxy EIPs (simpler, lower cost)
- **Public subnets** - needed for P2P, avoids NAT gateway cost
- **Single state** - one `terraform apply` deploys everything (no cross-stack data sources)
- **Provider aliases** - multi-region via `provider "aws" { alias = "eu_west_1" }` in a single root module

### Prerequisites

Before deploying the HA stack, you need:

1. **Route 53 hosted zone** - a domain managed in Route 53 (e.g., `example.com`). Create one in the AWS console or import an existing domain.

2. **Find your hosted zone ID:**
   ```bash
   aws route53 list-hosted-zones --query 'HostedZones[*].[Name,Id]' --output table
   ```
   The zone ID looks like `Z0123456789ABCDEF`.

3. **Choose your RPC domain** - a subdomain within the hosted zone (e.g., `rpc.eth.example.com`). Terraform creates the Route 53 latency-based A records automatically - you do not create them manually.

4. **EC2 key pairs** - must exist in each region you deploy to. Create them in the AWS console:
   ```bash
   # Create key pair in us-east-1
   aws ec2 create-key-pair --region us-east-1 --key-name my-key-us-east \
     --query 'KeyMaterial' --output text > ~/.ssh/my-key-us-east.pem
   chmod 400 ~/.ssh/my-key-us-east.pem

   # Create key pair in eu-west-1
   aws ec2 create-key-pair --region eu-west-1 --key-name my-key-eu-west \
     --query 'KeyMaterial' --output text > ~/.ssh/my-key-eu-west.pem
   chmod 400 ~/.ssh/my-key-eu-west.pem
   ```

5. **HCP Terraform workspace** - for remote state (same as single-node stacks).

**What Terraform creates for DNS:**
- HTTPS health checks per HAProxy EIP (`:443 /health`, 30s interval, 3 failure threshold)
- Calculated health checks per region (healthy if ANY HAProxy in that region is healthy)
- One latency-based A record per region containing all HAProxy IPs in that region
- The `domain` is also passed to Ansible as `haproxy_domain` for TLS cert issuance (Let's Encrypt Certbot DNS-01)

### Setup

```bash
cd terraform/stacks/aws-ha/ethereum/mainnet

# 1. Configure HCP Terraform backend
cp cloud.tf.example cloud.tf
# Edit cloud.tf: set your organization and workspace name

# 2. Configure HA variables
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars (see Configuration section below)

# 3. Initialize
terraform init
```

### Configuration

The HA stack uses a single `terraform.tfvars` file with a `regions` map. Each region defines its own VPC, subnets, backend blockchain nodes, and HAProxy LB instances:

```hcl
# terraform.tfvars
project_name    = "ethereum-ha"
chain           = "ethereum"
network         = "mainnet"

# DNS - Route 53 latency routing + HAProxy TLS cert domain
domain          = "rpc.eth.example.com"          # Your RPC subdomain (must be in the hosted zone)
route53_zone_id = "Z0123456789ABCDEFGHIJ"        # From: aws route53 list-hosted-zones

regions = {
  "us-east-1" = {
    vpc_cidr     = "10.100.0.0/16"
    subnet_cidrs = ["10.100.0.0/24", "10.100.1.0/24"]
    azs          = ["us-east-1a", "us-east-1b"]
    key_name             = "my-key-us-east"
    ssh_private_key_file = "~/.ssh/my-key-us-east.pem"

    # Backend blockchain nodes (auto round-robin across AZs)
    node_count               = 2
    node_instance_type       = "m7i.2xlarge"
    node_root_volume_size_gb = 50
    node_data_volume_size_gb = 3000

    # HAProxy load balancers (auto round-robin across AZs)
    haproxy_count              = 2
    haproxy_instance_type      = "c6i.large"
    haproxy_root_volume_size_gb = 30
  }

  "eu-west-1" = {
    vpc_cidr     = "10.101.0.0/16"
    subnet_cidrs = ["10.101.0.0/24", "10.101.1.0/24"]
    azs          = ["eu-west-1a", "eu-west-1b"]
    key_name             = "my-key-eu-west"
    ssh_private_key_file = "~/.ssh/my-key-eu-west.pem"

    node_count               = 2
    node_instance_type       = "m7i.2xlarge"
    node_root_volume_size_gb = 50
    node_data_volume_size_gb = 3000

    haproxy_count              = 2
    haproxy_instance_type      = "c6i.large"
    haproxy_root_volume_size_gb = 30
  }
}
```

### HA Variables Reference

**Root-level variables:**

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `project_name` | No | `blockchain` | Resource name prefix |
| `chain` | No | `ethereum` | Chain name for Ansible inventory groups |
| `network` | No | `mainnet` | Network name for Ansible inventory groups |
| `domain` | Yes | - | FQDN for Route 53 latency routing (e.g., `rpc.eth.example.com`) |
| `route53_zone_id` | Yes | - | Route 53 hosted zone ID for the domain |
| `regions` | Yes | - | Map of per-region configurations (see below) |

**Per-region configuration (`regions` map values):**

| Key | Required | Default | Description |
|-----|----------|---------|-------------|
| `vpc_cidr` | Yes | - | VPC CIDR block (must be unique per region) |
| `subnet_cidrs` | Yes | - | List of public subnet CIDRs within the VPC |
| `azs` | Yes | - | Availability zones matching `subnet_cidrs` |
| `key_name` | Yes | - | EC2 key pair name (must exist in the target region) |
| `ssh_private_key_file` | No | `""` | Path to SSH private key (e.g., `~/.ssh/my-key.pem`). Sets `ansible_ssh_private_key_file` per host. |
| `allowed_ssh_cidrs` | No | `[]` | VPN/office CIDRs for SSH access |
| `p2p_allowed_cidrs` | No | `["0.0.0.0/0"]` | CIDRs allowed to reach P2P ports (restrict for private peering) |
| `node_count` | No | `2` | Number of backend blockchain nodes |
| `node_instance_type` | Yes | - | EC2 instance type for backend nodes |
| `node_root_volume_size_gb` | No | `50` | Root volume size in GB |
| `node_data_volume_size_gb` | Yes | - | Data volume size in GB |
| `node_data_volume_type` | No | `gp3` | Data volume type |
| `node_data_volume_iops` | No | `3000` | Data volume IOPS |
| `node_data_volume_throughput` | No | `125` | Data volume throughput (MB/s) |
| `node_data_device_name` | No | `/dev/sdf` | EBS device name (NVMe instances remap to `/dev/nvme1n1`) |
| `node_associate_eip` | No | `false` | Assign Elastic IP to backend nodes (not needed - nodes use private IPs for RPC) |
| `node_type` | No | `full` | Node type: `full` or `archive` |
| `execution_client` | No | auto | Auto-detect from `node_type` (archive=reth, full=geth) |
| `consensus_client` | No | auto | Auto-detect from `node_type` (archive=lighthouse, full=prysm) |
| `haproxy_count` | No | `2` | Number of HAProxy LB nodes |
| `haproxy_instance_type` | Yes | - | EC2 instance type for HAProxy nodes |
| `haproxy_root_volume_size_gb` | No | `30` | Root volume size in GB |

Nodes are automatically distributed round-robin across availability zones. For example, with 3 nodes and 2 AZs: node-1 in AZ-a, node-2 in AZ-b, node-3 in AZ-a.

### Deploy

```bash
cd terraform/stacks/aws-ha/ethereum/mainnet

# Preview all resources across both regions + DNS
terraform plan

# Deploy everything in one command
terraform apply
# -> Provisions: VPCs, subnets, security groups, EC2 instances, EBS volumes,
#    EIPs, IAM roles, Route 53 health checks + latency records
# -> Auto-generates: ansible/inventory/ethereum_mainnet_aws_ha_terraform_state.yml
```

### Ansible Deployment (After Terraform)

After `terraform apply` completes, configure the nodes with Ansible:

```bash
cd ansible
export TF_TOKEN_app_terraform_io="your-api-token"
# SSH keys are configured per-region via ssh_private_key_file in terraform.tfvars.
# Terraform sets ansible_ssh_private_key_file on each host automatically.
# No need to export ANSIBLE_PRIVATE_KEY_FILE.

# Create vault files before running any playbook.
# Ansible loads vault files for every group a host belongs to - both are required.

# HAProxy LB nodes - real API key and stats password
ansible-vault create inventory/group_vars/haproxy_lb/vault.yml
# vault_haproxy_api_key: "your-uuid4-api-key"
# vault_haproxy_stats_password: "your-stats-password"

# Backend ethereum nodes - empty (HAProxy runs on dedicated LB nodes, not co-located)
ansible-vault create inventory/group_vars/ethereum/vault.yml
# vault_haproxy_api_key: ""
# vault_haproxy_stats_password: ""

# Step 1: Verify connectivity to all nodes (both regions)
ansible -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml all -m ping

# Step 2: Deploy backend blockchain nodes (all regions at once)
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/ethereum.yml

# Step 3: Deploy HAProxy LBs (all regions at once)
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml
```

**Target a specific region:**

```bash
# Backend nodes in us-east-1 only
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/ethereum.yml --limit region_us_east_1

# HAProxy LBs in eu-west-1 only
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml --limit region_eu_west_1
```

**Update HAProxy config only:**

```bash
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml --tags haproxy
```

See [Ansible HA Deployment](ansible.md#ha-multi-region-deployment) for full Ansible details including vault setup, inventory groups, and backend discovery.

### Adding a Third Region

Adding a new region requires three changes in the root stack:

1. **Add provider alias** in `versions.tf`:
   ```hcl
   provider "aws" {
     alias  = "ap_southeast_1"
     region = "ap-southeast-1"
   }
   ```

2. **Add regional module** in `main.tf`:
   ```hcl
   module "ap_southeast_1" {
     source    = "../../../../modules/ha-region"
     providers = { aws = aws.ap_southeast_1 }
     region      = "ap-southeast-1"
     region_slug = "ap_southeast_1"
     ...
   }
   ```

3. **Add region entry** in `terraform.tfvars`:
   ```hcl
   regions = {
     "us-east-1"        = { ... }
     "eu-west-1"        = { ... }
     "ap-southeast-1"   = { ... }  # New region
   }
   ```

4. **Update DNS merge** in `main.tf` to include the new region's HAProxy endpoints:
   ```hcl
   module "dns" {
     source    = "../../../../modules/ha-dns"
     endpoints = merge(
       module.us_east_1.haproxy_endpoints,
       module.eu_west_1.haproxy_endpoints,
       module.ap_southeast_1.haproxy_endpoints,  # New
     )
     ...
   }
   ```

Then run `terraform apply` - the new region's infrastructure, health checks, and DNS records are created alongside the existing regions.

---

## HA Multi-Region - Arbitrum

The Arbitrum HA stack follows the same multi-region pattern as Ethereum but uses the `ha-region-arb` module.

**Key differences from Ethereum HA:**
- **No P2P ports** - Arbitrum is an L2 that syncs from the sequencer feed; no inbound P2P required
- **RPC port 8547** - a chain-specific internal RPC security group (port 8547) replaces the Ethereum 8545/8546 SG
- **No EL/CL split** - single Nitro process; no `execution_client`/`consensus_client` overrides
- **node_type**: `full` (pruned, ~2.1 TB) or `archive` (~37 TB, sync from genesis)

```bash
cd terraform/stacks/aws-ha/arbitrum/mainnet
cp cloud.tf.example cloud.tf
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform apply
# -> Generates: ansible/inventory/arbitrum_mainnet_aws_ha_terraform_state.yml
```

After Terraform, deploy with Ansible:

```bash
cd ansible
# Create vault files
ansible-vault create inventory/group_vars/haproxy_lb/vault.yml
# vault_haproxy_api_key: "your-uuid4-api-key"
# vault_haproxy_stats_password: "your-stats-password"

ansible-vault create inventory/group_vars/arbitrum/vault.yml
# vault_arbitrum_parent_chain_url: "https://your-eth-l1-rpc"
# vault_arbitrum_beacon_url: "https://your-beacon:5052"
# vault_haproxy_api_key: ""
# vault_haproxy_stats_password: ""

# Step 1: Backend Arbitrum nodes
ansible-playbook -i inventory/arbitrum_mainnet_aws_ha_terraform_state.yml playbooks/arbitrum.yml

# Step 2: HAProxy LBs
ansible-playbook -i inventory/arbitrum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml
```

---

## HA Multi-Region - Avalanche

The Avalanche HA stack follows the same multi-region pattern using the `ha-region-avax` module.

**Key differences from Ethereum HA:**
- **P2P staking port 9651** - AvalancheGo requires inbound P2P for validator/peer communication
- **HTTP API port 9650** - a chain-specific internal RPC security group (port 9650) is created
- **C-chain RPC path** - JSON-RPC served at `/ext/bc/C/rpc` (not `/`); HAProxy health check uses this path automatically via `haproxy_health_check_uri` in `group_vars/avalanche/`
- **No EL/CL split** - single AvalancheGo process; no `execution_client`/`consensus_client` overrides

```bash
cd terraform/stacks/aws-ha/avalanche/mainnet
cp cloud.tf.example cloud.tf
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform apply
# -> Generates: ansible/inventory/avalanche_mainnet_aws_ha_terraform_state.yml
```

After Terraform, deploy with Ansible:

```bash
cd ansible
# Create vault files
ansible-vault create inventory/group_vars/haproxy_lb/vault.yml
# vault_haproxy_api_key: "your-uuid4-api-key"
# vault_haproxy_stats_password: "your-stats-password"

ansible-vault create inventory/group_vars/avalanche/vault.yml
# vault_haproxy_api_key: ""
# vault_haproxy_stats_password: ""

# Step 1: Backend AvalancheGo nodes
ansible-playbook -i inventory/avalanche_mainnet_aws_ha_terraform_state.yml playbooks/avalanche.yml

# Step 2: HAProxy LBs
ansible-playbook -i inventory/avalanche_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml
```

**Note:** The C-chain RPC endpoint is available at `https://<domain>/ext/bc/C/rpc` after deployment.
