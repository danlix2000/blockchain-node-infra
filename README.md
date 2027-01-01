<p align="center">
  <img src="images/technologies.png" alt="AWS, Terraform, Ansible, Docker, HAProxy, Latitude.sh, OVHcloud, Ethereum, Avalanche, Arbitrum, Optimism and BNB Chain">
</p>

<h1 align="center">Blockchain Node Infrastructure<br>and RPC High Availability</h1>

<p align="center">
  <a href="https://github.com/danlix2000/blockchain-node-infra/actions/workflows/ci.yml"><img src="https://github.com/danlix2000/blockchain-node-infra/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://developer.hashicorp.com/terraform"><img src="https://img.shields.io/badge/Terraform-%3E%3D%201.10-7B42BC" alt="Terraform 1.10 or later"></a>
  <a href="https://docs.ansible.com/"><img src="https://img.shields.io/badge/Ansible-9%20%7C%2010-EE0000" alt="Ansible 9 or 10"></a>
  <a href="https://ubuntu.com/server"><img src="https://img.shields.io/badge/Ubuntu-24.04%20LTS-E95420" alt="Ubuntu 24.04 LTS"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/Licence-MIT-blue" alt="Licence: MIT"></a>
</p>

**Infrastructure as code for full and archive blockchain nodes with secure and highly available RPC endpoints.** The project deploys nodes for Ethereum, Avalanche, Arbitrum, Optimism and BNB Smart Chain. Terraform creates the AWS infrastructure, or imports bare-metal servers that were ordered from Latitude.sh or OVHcloud beforehand. Ansible then configures every host in the same way and runs the blockchain clients in Docker containers or as native binaries.

HAProxy gives RPC clients access over TLS with an API key. For Ethereum, Arbitrum and Avalanche, Amazon Route 53 can spread the requests over several AWS regions and direct clients away from a failed region. Tools for block lag monitoring and RPC load testing support the operation.

## Contents

- [Key features](#key-features)
- [System architecture](#system-architecture)
- [Technology stack](#technology-stack)
- [Supported networks and node configurations](#supported-networks-and-node-configurations)
- [Provisioning and deployment workflow](#provisioning-and-deployment-workflow)
- [Multi-region high availability](#multi-region-high-availability)
- [Security architecture](#security-architecture)
- [Monitoring and operational tools](#monitoring-and-operational-tools)
- [MCP integration](#mcp-integration)
- [Validation status](#validation-status)
- [Getting started](#getting-started)
- [Repository structure](#repository-structure)
- [Documentation](#documentation)
- [Infrastructure cleanup](#infrastructure-cleanup)
- [Known limitations](#known-limitations)
- [Licence](#licence)

## Key features

- **AWS provisioning.** Terraform creates the network, security groups, instances, encrypted volumes and DNS records. Each combination of platform, blockchain and network has its own stack and state.
- **Bare-metal integration.** Terraform imports pre-ordered servers from Latitude.sh and OVHcloud by their ID or service name. It does not order servers.
- **One configuration for all platforms.** Ansible reads the hosts from the Terraform state and applies the same roles on AWS and on bare metal.
- **Docker and native deployments.** Most clients run with Docker Compose. Erigon and bsc-reth are built from source and run as systemd services.
- **Full and archive nodes.** Eight client configurations cover five blockchains, including the test networks Sepolia and Fuji.
- **Secure RPC access.** HAProxy terminates TLS with certificates from Let's Encrypt and accepts only requests with a valid API key.
- **Multi-region high availability.** Route 53 directs each client to the healthy AWS region with the lowest latency.
- **Operational tools.** Scripts measure block lag, RPC latency and the behaviour of nodes under load.

## System architecture

![Architecture: Terraform creates hosts in an AWS account or imports servers from Latitude.sh and OVHcloud. Ansible configures every host with HAProxy, a blockchain client and a data directory. RPC clients resolve the domain in Route 53 and send their requests to HAProxy.](images/architecture.png)

The platforms differ in the origin and the protection of the hosts:

| Aspect | AWS | Latitude.sh and OVHcloud |
|---|---|---|
| Host | Created by Terraform as an EC2 instance | Ordered in the provider console, then imported into the Terraform state |
| Network protection | VPC with security groups | UFW, configured by Ansible |
| Chain data | Encrypted EBS volume | Local disk, or a RAID-0 array of several disks |
| DNS record | Optional, in Route 53 | Optional, in Route 53 |
| Route 53 access for certificates | IAM instance profile | IAM access key in Ansible Vault |

Terraform also generates the Ansible inventory for each stack. HAProxy runs on the blockchain host in the single-node stacks and on separate instances in the multi-region stacks.

## Technology stack

| Responsibility | Technologies |
|---|---|
| Infrastructure as code | Terraform, HCP Terraform for the remote state |
| Configuration management | Ansible, Ansible Vault |
| AWS services | Amazon VPC, Amazon EC2, Amazon EBS, Elastic IP, AWS IAM, Amazon Route 53 |
| Bare metal | Latitude.sh, OVHcloud, Linux software RAID, UFW |
| Blockchain clients | Reth, Lighthouse, Geth, Prysm, Erigon, AvalancheGo, Nitro, Arbitrum Classic, op-reth, op-node, bsc-reth |
| Client runtime | Docker Compose, systemd |
| RPC access | HAProxy, Let's Encrypt, Certbot |
| Operational tools | Python, flood, Model Context Protocol |
| Continuous integration | GitHub Actions, ansible-lint, yamllint, Trivy, Checkov |

## Supported networks and node configurations

| Blockchain | Networks | Clients | Node types | Deployment | Role | Platforms |
|---|---|---|---|---|---|---|
| Ethereum | Mainnet, Sepolia | Reth and Lighthouse | Archive | Docker | `ethereum` | AWS, Latitude.sh, OVHcloud |
| Ethereum | Mainnet, Sepolia | Geth and Prysm | Full | Docker | `ethereum` | AWS, Latitude.sh, OVHcloud |
| Ethereum | Mainnet, Sepolia | Erigon with Caplin | Full, archive | Native binary | `erigon` | AWS, Latitude.sh, OVHcloud |
| Avalanche | Mainnet, Fuji | AvalancheGo | Full, archive | Docker | `avalanche` | AWS, Latitude.sh, OVHcloud |
| Arbitrum | Mainnet, Sepolia | Nitro | Full, archive | Docker | `arbitrum` | AWS, Latitude.sh, OVHcloud |
| Arbitrum | Mainnet | Classic | Archive | Docker | `arbitrum` | AWS, Latitude.sh, OVHcloud |
| Optimism | Mainnet | op-reth and op-node | Full, archive | Docker | `optimism` | AWS |
| BNB Smart Chain | Mainnet | bsc-reth | Archive | Native binary | `bnb` | AWS |

The multi-region stacks on AWS support Mainnet nodes for Ethereum with Geth and Prysm (full) or Reth and Lighthouse (archive), for Arbitrum with Nitro, and for Avalanche.

The role selects the playbook with the same name. The client versions are pinned in [`ansible/inventory/group_vars`](ansible/inventory/group_vars). All configurations in the table are implemented, and the [validation status](#validation-status) shows which of them have recorded live results.

Some nodes have additional requirements:

- **Arbitrum and Optimism** need an Ethereum execution RPC endpoint and a Beacon API that provides the required blobs. Sepolia nodes need endpoints for Sepolia.
- **Arbitrum Mainnet** needs a Nitro and a Classic archive node for the complete history. Terraform connects them when both belong to the same stack. The Classic image is frozen, so keep its version.
- **Optimism** cannot synchronise from genesis and needs a snapshot. For BNB Smart Chain, a snapshot is recommended. Restore it [before the first start](#optimism-and-bnb-smart-chain).

<details>
<summary><strong>Recommended resources</strong></summary>

| Node | vCPU | Memory | Data volume | Approximate chain data |
|---|---|---|---|---|
| Ethereum Mainnet, Reth and Lighthouse, archive | 16 | 64 GB | 5 TB | 3.5 TB |
| Ethereum Mainnet, Geth and Prysm, full | 8 | 32 GB | 2 TB | 1.2 TB |
| Ethereum Mainnet, Erigon, full | 8 | 32 GB | 2 TB | 1.5 TB |
| Ethereum Mainnet, Erigon, archive | 16 | 64 GB | 3 TB | 2.5 TB |
| Avalanche Mainnet, full | 8 | 32 GB | 2 TB | 500 GB |
| Avalanche Mainnet, archive | 16 | 64 GB | 16 TB | 13.5 TB |
| Avalanche Fuji, full | 8 | 32 GB | 1 TB | 500 GB |
| Avalanche Fuji, archive | 16 | 64 GB | 3 TB | 2 TB |
| Arbitrum Mainnet, Nitro, full | 8 | 32 GB | 5 TB | 2.1 TB |
| Arbitrum Mainnet, Nitro, archive | 32 | 128 GB | 50 TB | 37 TB |
| Arbitrum Mainnet, Classic, archive | 4 | 16 GB | 2 TB | 700 GB |
| Arbitrum Sepolia, Nitro, full | 4 | 16 GB | 3 TB | 1.7 TB |
| Arbitrum Sepolia, Nitro, archive | 16 | 64 GB | 25 TB | 20 TB |
| Optimism Mainnet, full | 8 | 32 GB | 1 TB | Not recorded |
| Optimism Mainnet, archive | 16 | 64 GB | 3 TB | Not recorded |
| BNB Smart Chain Mainnet, archive | 32 | 128 GB | 20 TB | 15 TB |

The chain data of Avalanche and Arbitrum was recorded in February 2026. All chains grow, so check the current size before you order storage. The example files of the stacks differ from this table in some values. Ethereum Sepolia uses smaller instances and volumes, Avalanche Fuji uses smaller instances, and the multi-region Arbitrum stack provides only 2.5 TB for each node. The BNB Smart Chain example uses one gp3 volume with 16,000 IOPS and a throughput of 1,000 MB/s.

Vendor requirements: [Reth](https://reth.rs/run/system-requirements/), [Geth](https://geth.ethereum.org/docs/getting-started/hardware-requirements), [Erigon](https://docs.erigon.tech/get-started/hardware-requirements) and [AvalancheGo](https://build.avax.network/docs/nodes/system-requirements).

</details>

<details>
<summary><strong>Network ports</strong></summary>

| Component | Inbound P2P ports | RPC, API and metrics ports |
|---|---|---|
| Reth, Geth | 30303 TCP and UDP | 8545 HTTP, 8546 WebSocket |
| Lighthouse | 9000 TCP and UDP, 9001 UDP | 5052 Beacon API |
| Prysm | 13000 TCP, 12000 UDP | 3500 Beacon API |
| Erigon with Caplin | 30303, 30304 and 42069 TCP and UDP, 4000 UDP, 4001 TCP | 8545 HTTP, 8546 WebSocket, 8551 Engine API, 9090 gRPC |
| AvalancheGo | 9651 TCP and UDP | 9650 HTTP, with the C-Chain at `/ext/bc/C/rpc` |
| Arbitrum Nitro | None | 8547 HTTP and WebSocket |
| Arbitrum Classic | None | 8547 HTTP, 8548 WebSocket |
| op-reth | 30304 TCP and UDP | 8555 HTTP, 8556 WebSocket, 8557 Engine API, 9106 metrics |
| op-node | 9001 TCP and UDP | 8558 RPC, 9206 metrics |
| bsc-reth | 30303 and 30304 TCP and UDP | 8545 HTTP, 8546 WebSocket, 8551 Engine API, 7061 metrics |

On AWS, the security groups open the P2P ports of the selected clients. On bare metal, UFW opens the [ports of each role](docs/ansible.md#what-each-role-opens). HAProxy accepts public connections on port 443 and redirects port 80 to it. Its statistics page (8404) and the optional Prometheus metrics (8405) listen only on localhost.

</details>

## Provisioning and deployment workflow

![Workflow in four stages: prepare the accounts and settings, provision with Terraform by creating AWS resources or importing servers, configure the hosts with Ansible, then verify and operate the nodes.](images/deployment-workflow.png)

1. **Prepare.** Create an HCP Terraform workspace, order bare-metal servers if you need them, and define the nodes and secrets.
2. **Provision.** Run Terraform in one stack, for example `terraform/stacks/aws/ethereum/mainnet`. It writes the inventory file `ansible/inventory/<chain>_<network>_<platform>_terraform_state.yml`.
3. **Configure.** Run the playbook of each node role. It prepares the host, starts the client and configures HAProxy. Bare-metal servers with several data disks need the playbook `raid.yml` first.
4. **Verify and operate.** Check the synchronisation and the HTTPS endpoint. To [upgrade a client](docs/ops.md#upgrading-clients), change its pinned version and run the same playbook again.

[Getting started](#getting-started) shows the commands. The Ansible guide describes further [deployment scenarios](docs/ansible.md#deployment-scenarios), such as stacks with mixed roles or the update of HAProxy alone.

## Multi-region high availability

![Multi-region architecture: Route 53 resolves the RPC domain with latency records and health checks. Clients connect directly to HAProxy instances with Elastic IPs in two AWS regions, and each instance forwards requests to both blockchain nodes of its region.](images/ha-multi-region.png)

One Terraform stack deploys the same RPC service in two AWS regions. Route 53 resolves the domain and checks the endpoints, but it carries no RPC traffic. The requests go directly from the client to an HAProxy instance in the selected region.

| Component | Implementation |
|---|---|
| DNS routing | One latency record for each region, with the Elastic IPs of its HAProxy instances and a TTL of 60 seconds |
| Health checks | Route 53 requests `/health` from every HAProxy instance over HTTPS. A calculated check keeps a region in service while at least one of its instances is healthy |
| Load balancers | Two HAProxy instances for each region, in separate Availability Zones, terminate TLS and check the API key |
| Blockchain nodes | Two nodes for each region, in separate Availability Zones, receive requests on their private addresses |
| Failure of a node | HAProxy stops sending requests to a node that does not answer its RPC check |
| Failure of a region | Route 53 returns only the addresses of the other region, and clients follow with their next DNS lookup |

The number of HAProxy instances and nodes is configurable in `terraform.tfvars`. Two playbooks configure the nodes and the load balancers. The load balancers read the API key from their own vault file:

```bash
cd terraform/stacks/aws-ha/ethereum/mainnet
cp cloud.tf.example cloud.tf
cp terraform.tfvars.example terraform.tfvars
# Edit both files before you continue.
terraform init
terraform apply

cd ../../../../../ansible
ansible-vault create inventory/group_vars/haproxy_lb/vault.yml
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/ethereum.yml
ansible-playbook -i inventory/ethereum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml
```

The load balancer playbook uses the Ethereum RPC ports by default. For the other two stacks, pass the values of their clients:

```bash
# Arbitrum
ansible-playbook -i inventory/arbitrum_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml \
  -e haproxy_backend_http_port=8547 -e haproxy_backend_ws_port=8547

# Avalanche
ansible-playbook -i inventory/avalanche_mainnet_aws_ha_terraform_state.yml playbooks/haproxy-lb.yml \
  -e haproxy_backend_http_port=9650 -e haproxy_backend_ws_port=9650 \
  -e haproxy_health_check_uri=/ext/bc/C/rpc
```

The guides cover the [infrastructure](docs/terraform.md#ha-multi-region-aws), the [configuration with its vault files](docs/ansible.md#ha-multi-region-deployment) and the steps for [a third region](docs/terraform.md#adding-a-third-region).

<details>
<summary><strong>Verify a multi-region deployment</strong></summary>

Run these commands in the directory of the stack. Replace the example domain and addresses, and set `HEALTH_CHECK_ID` and `API_KEY` first.

```bash
# Addresses of the load balancers and IDs of the endpoint checks
terraform output us_east_1_haproxy_instances
terraform output eu_west_1_haproxy_instances
terraform output ha_dns_health_check_ids

# Status of one endpoint check
aws route53 get-health-check-status --health-check-id "$HEALTH_CHECK_ID" \
  --query 'HealthCheckObservations[*].[Region,StatusReport.Status]' --output table

# Addresses that Route 53 returns for your location
dig +short rpc.eth.example.com

# Health and block number of each load balancer, independent of DNS
DOMAIN=rpc.eth.example.com
for IP in 192.0.2.10 192.0.2.11 198.51.100.10 198.51.100.11; do
  curl -s -o /dev/null -w "$IP /health %{http_code}\n" \
    --resolve "$DOMAIN:443:$IP" "https://$DOMAIN/health"
  curl -s --resolve "$DOMAIN:443:$IP" "https://$DOMAIN/" \
    -H "X-API-Key: $API_KEY" -H 'Content-Type: application/json' \
    -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}'
done
```

`/health` needs no API key. It returns 200 while at least one node of the region answers RPC requests, and 503 otherwise. Different block numbers indicate a node that is behind. For Avalanche, send the RPC request to the path `/ext/bc/C/rpc`.

</details>

## Security architecture

| Layer | Controls |
|---|---|
| Network on AWS | Security groups accept SSH only from configured addresses. They open the P2P ports of the selected clients and the ports 80 and 443 for HAProxy |
| Network on bare metal | UFW denies incoming traffic by default. Trusted addresses can reach SSH and the RPC ports, while P2P and HTTPS are public |
| RPC access | HAProxy requires TLS 1.2 or later and an API key in the `X-API-Key` header or the `apikey` URL parameter. Other requests receive status 403 |
| Certificates | Certbot obtains and renews Let's Encrypt certificates through DNS records in Route 53 |
| AWS permissions | The instance profile permits only the Route 53 actions that Certbot needs. Instances require IMDSv2 |
| Data at rest | All EBS volumes are encrypted |
| Secrets | API keys, passwords and the Ethereum endpoint URLs are stored in Ansible Vault files that Git ignores |

> [!IMPORTANT]
> Depending on the client, the RPC port listens on localhost or on all interfaces. The security groups and UFW block external access to it, so keep these rules in place. HAProxy checks the API key only if the vault contains one.

The operations guide contains a [security checklist](docs/ops.md#security-checklist) for each platform.

## Monitoring and operational tools

| Tool | Purpose |
|---|---|
| [Block lag monitor](tools/block-lag-monitor/README.md) | Measures block lag and RPC latency for groups of endpoints and estimates when a node will have caught up. Separate scripts cover EVM networks and Avalanche |
| [Load test](tools/load-test/README.md) | Runs flood against one or more nodes, with separate suites for full and archive nodes, and writes CSV and Markdown reports |
| HAProxy | Provides a local statistics page and optional Prometheus metrics |

Both tools read their targets from a local file that Git ignores. The [operations guide](docs/ops.md) covers the synchronisation status, service management and upgrades of the Ethereum, Avalanche and Arbitrum clients, as well as disks and troubleshooting. The playbooks for Optimism and BNB Smart Chain print the status commands of their services at the end.

## MCP integration

The optional server `blockchain-infra` connects the repository to clients of the Model Context Protocol (MCP). Its eleven tools read the local Terraform and Ansible files and query RPC endpoints. They change neither the configuration nor the infrastructure.

| Purpose | Tools | Requirement |
|---|---|---|
| Configuration and versions | `list_chains`, `get_versions`, `get_chain_config`, `check_drift`, `get_stack_info` | Local repository |
| Node status | `node_health`, `get_block_lag` | Reachable RPC endpoint |
| Endpoint groups | `list_endpoint_groups`, `check_endpoint_group` | `endpoints.json` of the block lag monitor |
| Load test settings | `list_load_test_nodes`, `list_load_test_suites` | `nodes.json` of the load test |

The server works with the Claude Code CLI and the Claude Code extension for VS Code. The [MCP server guide](ai/mcp-server/README.md) describes the setup and contains example queries.

## Validation status

The repository contains recorded results from live infrastructure only for these deployments:

| Deployment | Recorded result |
|---|---|
| Ethereum Mainnet on AWS, multi-region | All six Route 53 health checks were healthy, and both latency records contained two addresses. `/health` returned 200 on all four HAProxy instances. `eth_blockNumber` was answered through each instance and through the domain while the nodes were still synchronising |
| Ethereum Mainnet on Latitude.sh | Terraform managed a pre-ordered server and generated the inventory. Ansible created a RAID-0 array from two disks and mounted it at `/data`. The record ends before the client deployment |
| MCP server | Claude Code connected to the server and listed the pinned client versions |

There are no recorded live results for the single-node stacks on AWS, for OVHcloud, or for Erigon, Avalanche, Arbitrum, Optimism and BNB Smart Chain. A regional failover has not been recorded either. Test these configurations in a separate environment before you rely on them.

GitHub Actions runs static checks for pull requests and for the `main` branch. They validate the Terraform stacks, playbooks and Compose examples and report the findings of Trivy and Checkov. The Terraform validation and the playbook syntax check do not include Optimism and BNB Smart Chain.

<details>
<summary><strong>Screenshots of the Latitude.sh deployment</strong></summary>

Terraform output for the pre-ordered server, with the identifiers and the address removed:

![Terraform output with the server details and the generated inventory file](images/latitude-tf-apply.png)

Result of the RAID-0 playbook:

![Ansible output with the RAID-0 device, the file system, the mount point and the two disks](images/ansible-raid0-complete.png)

The operations guide contains the [complete series](docs/ops.md#deployment-screenshots).

</details>

<a id="quick-start"></a>

## Getting started

This example deploys an Ethereum Sepolia full node on AWS and creates billable resources. The other single-node stacks follow the same steps.

### Prerequisites

- Linux or macOS with Git, Terraform 1.10 or later, Python 3.10 or later and the AWS CLI
- An HCP Terraform organisation with one workspace for each stack. Set the execution mode of the workspace to **Local**
- [AWS credentials](docs/terraform.md#aws-credentials). Bare-metal stacks need them only for Route 53 and the certificates
- A public Route 53 hosted zone for the RPC domain
- For bare metal, the [API credentials of the provider](docs/terraform.md#remote-state-hcp-terraform) and at least one ordered server

### 1. Install the dependencies

```bash
git clone https://github.com/danlix2000/blockchain-node-infra.git
cd blockchain-node-infra
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
(cd ansible && ansible-galaxy collection install -r requirements.yml)
```

### 2. Provision the infrastructure

```bash
terraform login
cd terraform/stacks/aws/ethereum/sepolia
cp cloud.tf.example cloud.tf
cp terraform.tfvars.example terraform.tfvars
cp nodes.tfvars.example nodes.tfvars
```

Edit the three copies. Git ignores them.

- `cloud.tf`: HCP Terraform organisation and workspace
- `terraform.tfvars`: region, key pair, allowed SSH addresses and `route53_zone_id`
- `nodes.tfvars`: enable the node `full` and set its `domain`

```bash
terraform init
terraform plan -var-file=nodes.tfvars -out=tfplan
terraform apply tfplan
```

### 3. Configure the secrets

```bash
cd ../../../../../ansible
(umask 077 && openssl rand -base64 32 > .vault_password)
uuidgen
ansible-vault create inventory/group_vars/ethereum/vault.yml
```

Keep a copy of the vault password in a password manager. Enter the output of `uuidgen` as the API key:

```yaml
vault_haproxy_api_key: "<api-key>"
vault_haproxy_stats_password: "<statistics-password>"
```

Then set `haproxy_certbot_email` in `inventory/group_vars/all/main.yml`. Git tracks this file, so keep your values out of public commits. The [vault guide](docs/ansible.md#ansible-vault-setup) explains the files for the other roles. Use a different API key for each role.

### 4. Deploy the node

Host key checking is enabled. Connect to each new host once with SSH and confirm its key before you run a playbook.

```bash
export ANSIBLE_PRIVATE_KEY_FILE=~/.ssh/my-key.pem
ansible -i inventory/ethereum_sepolia_aws_terraform_state.yml all -m ping
ansible-playbook -i inventory/ethereum_sepolia_aws_terraform_state.yml playbooks/ethereum.yml
```

Use `--limit` to select hosts, `--tags haproxy` to update only HAProxy, or `--skip-tags haproxy` to deploy a node without it.

### 5. Verify the endpoint

```bash
read -rs API_KEY
curl -s -o /dev/null -w '%{http_code}\n' https://full.rpc.sepolia.example.com/
curl -s https://full.rpc.sepolia.example.com/ \
  -H "X-API-Key: $API_KEY" -H 'Content-Type: application/json' \
  -d '{"jsonrpc":"2.0","method":"eth_syncing","params":[],"id":1}'
```

Paste the API key at the first command. The request without a key must return 403. The second request returns the progress, or `false` when no synchronisation is running.

### Bare-metal servers

- **Latitude.sh:** order the server without RAID and enter its ID as `latitude_id`. Leave the field `raid` unset to avoid a reinstallation.
- **OVHcloud:** enter the `service_name` and `server_model`. To install a new server, set `skip_reinstall = false`. After this apply, change it to `true` and apply again.
- **Trusted addresses:** set `firewall_allowed_ips` in `inventory/group_vars/all/main.yml` before the first playbook. UFW blocks SSH from all other addresses.
- **Certificates:** store an IAM access key for Route 53 in the [vault file of the platform](docs/ansible.md#step-3-create-bare-metal-vault-aws-credentials-for-certbot).
- **Several data disks:** run `raid.yml` before the node playbook and [name the disks explicitly](docs/ansible.md#bare-metal-raid-0--node-deployment).

> [!WARNING]
> An apply with `skip_reinstall = false` reinstalls the operating system of an OVHcloud server and erases its disks. The RAID playbook erases the selected data disks.

### Optimism and BNB Smart Chain

Prepare the data volume before you restore a snapshot. Otherwise the files end up on the root volume.

1. Create the vault file of the role as in step 3. For Optimism, add the Ethereum endpoints to `inventory/group_vars/optimism/vault.yml`:

   ```yaml
   vault_optimism_l1_rpc_url: "https://ethereum-rpc.example.com"
   vault_optimism_l1_beacon_url: "https://ethereum-beacon.example.com"
   ```

2. Create the service user and mount the data volume at `/data`:

   ```bash
   ansible-playbook -i inventory/optimism_mainnet_aws_terraform_state.yml \
     playbooks/optimism.yml --tags common
   ```

3. On the host, extract the snapshot into the data directory and make the service user its owner:

   | Blockchain | Snapshot source | Data directory | Owner |
   |---|---|---|---|
   | Optimism | [datadirs.optimism.io](https://datadirs.optimism.io/) | `/data/op-reth` | `optimism` |
   | BNB Smart Chain | [bnb-chain/bsc-snapshots](https://github.com/bnb-chain/bsc-snapshots), MDBX format | `/data/reth-db` | `bnb` |

   ```bash
   sudo chown -R optimism:optimism /data/op-reth
   ```

4. Run the playbook again without `--tags`.

## Repository structure

```text
.
├── .github/workflows/         Static checks
├── ai/mcp-server/             Optional MCP server
├── ansible/
│   ├── inventory/group_vars/  Client versions, ports and platform settings
│   ├── playbooks/             Node roles, RAID-0 and load balancers
│   └── roles/                 Host preparation, clients, RAID-0 and HAProxy
├── docs/                      Terraform, Ansible and operations guides
├── examples/                  Standalone Docker Compose and systemd examples
├── images/                    Diagrams and deployment screenshots
├── terraform/
│   ├── modules/               Network, compute, regional and DNS modules
│   └── stacks/                One stack for each platform, chain and network
│       ├── aws/               Single-node stacks on AWS
│       ├── aws-ha/            Multi-region stacks on AWS
│       ├── latitude/          Latitude.sh servers
│       └── ovh/               OVHcloud servers
└── tools/
    ├── block-lag-monitor/     Block lag and latency measurement
    └── load-test/             RPC load tests with flood
```

## Documentation

| Guide | Content |
|---|---|
| [Terraform](docs/terraform.md) | Modules, credentials, remote state, node settings, DNS and multi-region stacks |
| [Ansible](docs/ansible.md) | Roles, vault files, firewall, RAID-0 and deployment scenarios |
| [Operations](docs/ops.md) | Node status, service management, upgrades, disks, troubleshooting and emergency procedures |
| [Static inventory](docs/static-inventory.md) | Deployment to existing servers without Terraform |
| [Block lag monitor](tools/block-lag-monitor/README.md) | Endpoint groups, options and output |
| [Load test](tools/load-test/README.md) | Test suites, request rates and reports |
| [MCP server](ai/mcp-server/README.md) | Setup, tools and example queries |

The standalone examples cover [Reth and Lighthouse](examples/docker/ethereum/reth-lighthouse/README.md), [Geth and Prysm](examples/docker/ethereum/geth-prysm/README.md) and [Erigon](examples/systemd/erigon/README.md).

## Infrastructure cleanup

Run `terraform destroy` in the directory of the stack. Its effect depends on the platform:

| Platform | Effect |
|---|---|
| AWS | Deletes the instances, the EBS volumes with the chain data, the network and the DNS records. Multi-region stacks also delete the health checks |
| Latitude.sh | Deletes the imported servers and the DNS records |
| OVHcloud | Deletes the DNS records and removes the servers from the Terraform state. The servers keep running, because the module sets `keep_service_after_destroy` |

> [!WARNING]
> Terraform manages an imported Latitude.sh server like a resource that it created. A destroy deletes the server, and so does an apply after you remove its entry from `nodes.tfvars`.

To keep a Latitude.sh server, remove it from the state first. Replace `full` with the name of the node in `nodes.tfvars`:

```bash
terraform state rm 'module.compute.latitudesh_server.node["full"]'
```

Review the plan before you confirm the deletion. Multi-region stacks have no `nodes.tfvars`, so omit the option there.

```bash
terraform plan -destroy -var-file=nodes.tfvars
terraform destroy -var-file=nodes.tfvars
```

The Route 53 hosted zone, the HCP Terraform workspace and your local settings remain.

## Known limitations

- **Live validation** covers only the deployments in the [validation status](#validation-status).
- **Health checks** confirm that a node answers RPC requests. They do not detect a node that is behind, so monitor the block lag separately.
- **DNS failover** applies to a complete region. If only one of its HAProxy instances fails, Route 53 still returns both addresses, and clients must retry.
- **RPC traffic** between HAProxy and the nodes of a multi-region stack uses HTTP inside the VPC.
- **Public subnets** contain all AWS instances, because most blockchain clients need inbound P2P connections.
- **Data protection** is not included. RAID-0 has no redundancy, and the loss of a disk requires a new synchronisation or a snapshot.
- **Monitoring** is limited to the included tools. The repository deploys no central monitoring or alerting platform.
- **Optimism and BNB Smart Chain** are available only on AWS and only for Mainnet.

## Licence

Released under the [MIT License](LICENSE). The product names and logos belong to their owners.
