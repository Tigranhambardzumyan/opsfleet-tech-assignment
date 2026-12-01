# EKS + Karpenter (Graviton & Spot)

Terraform POC that creates a **dedicated VPC**, an **Amazon EKS** cluster, and **Karpenter** with separate NodePools for **x86 (amd64)** and **Graviton (arm64)**. Non-critical envs prefer **Spot** (On-Demand fallback); prod is On-Demand only.

| Component | What you get |
|---|---|
| VPC | New multi-AZ VPC (public / private / intra) tagged for Karpenter discovery |
| EKS | Managed control plane + small bootstrap node group (runs the Karpenter controller) |
| Karpenter | Helm install + `EC2NodeClass` + arch NodePools (`x86-*`, `graviton-*`) with Spot-first in non-critical envs |
| Examples | Sample Deployments that pin workload architecture via `nodeSelector` |

## Architecture

![Opsfleet EKS + Karpenter POC — dedicated VPC, EKS, Karpenter x86 & Graviton Spot NodePools](./docs/architecture.png)

*POC flow: developer `kubectl apply` → pending pods → Karpenter → EC2 Spot/On-Demand nodes (amd64 or arm64). Cluster version in code/README sample: **EKS 1.37** (diagram label may show an older minor; use the variable value).*

## Prerequisites

- Terraform `>= 1.5.7`
- AWS credentials with permissions to create VPC, EKS, IAM, EC2, and related resources
- AWS CLI + `kubectl` (only needed to try the developer examples after apply)

## How to use this Terraform

From the repo root:

```bash
cd terraform

# Optional: remote state (copy and edit, or use local state for a quick POC)
# cp backend.hcl.example backend.hcl
# terraform init -backend-config=backend.hcl

terraform init -backend=false   # local state for a simple POC
```

Provide variables (env exports, `-var`, or a local `*.tfvars` file that you do **not** commit). Minimal POC example — OpenVPN / Transit Gateway off:

```bash
export TF_VAR_environment=opsfleet-dev
export TF_VAR_aws_region=us-east-1
export TF_VAR_ecr_public_region=us-east-1
export TF_VAR_cluster_name=opsfleet-eks
export TF_VAR_cluster_version=1.37          # latest EKS Kubernetes version
export TF_VAR_vpc_cidr=10.0.0.0/16
export TF_VAR_peer_vpc_cidr=10.10.0.0/16    # unused when TGW is disabled
export TF_VAR_enable_openvpn=false
export TF_VAR_create_transit_gateway=false
export TF_VAR_transit_gateway_id=""
export TF_VAR_transit_gateway_name=opsfleet-tgw
export TF_VAR_transit_gateway_asn=64512
export TF_VAR_openvpn_instance_type=t3.small
export TF_VAR_openvpn_allowed_cidrs='["0.0.0.0/0"]'
export TF_VAR_karpenter_chart_version=1.15.3
export TF_VAR_karpenter_cpu_limit=1000
export TF_VAR_bootstrap_instance_types='["m5.large"]'
export TF_VAR_bootstrap_min_size=2
export TF_VAR_bootstrap_max_size=3
export TF_VAR_bootstrap_desired_size=2
export TF_VAR_project_name=opsfleet
export TF_VAR_cost_center=opsfleet-dev

terraform plan
terraform apply
```

After apply, configure kubectl using the output hint:

```bash
aws eks update-kubeconfig --region us-east-1 --name opsfleet-eks
# or: $(terraform output -raw configure_kubectl)   # after adjusting for your shell
```

Destroy when finished:

```bash
terraform destroy
```

## Capacity preference (Spot vs On-Demand)

Karpenter uses **NodePool `weight`** (higher = tried first):

| Environment | Detected when | Order |
|---|---|---|
| Non-critical (dev) | `environment` matches `dev` / `nonprod` / `staging` | **Spot → On-Demand** |
| Critical (prod) | otherwise | **On-Demand only** (no Spot pools) |

Dev pools: `x86-spot`, `x86-on-demand`, `graviton-spot`, `graviton-on-demand`.  
Prod pools: `x86-on-demand`, `graviton-on-demand`.

## Developer guide: run a pod on x86 or Graviton

Karpenter provisions nodes from the matching arch NodePool when pods request an architecture.

| Goal | `nodeSelector` | Example manifest |
|---|---|---|
| x86 / amd64 | `kubernetes.io/arch: amd64` | [`examples/deployment-x86.yaml`](./examples/deployment-x86.yaml) |
| Graviton / arm64 | `kubernetes.io/arch: arm64` | [`examples/deployment-graviton.yaml`](./examples/deployment-graviton.yaml) |

```bash
# x86
kubectl apply -f examples/deployment-x86.yaml
kubectl get pods -l app=demo-x86 -o wide
kubectl get nodes -l kubernetes.io/arch=amd64

# Graviton
kubectl apply -f examples/deployment-graviton.yaml
kubectl get pods -l app=demo-graviton -o wide
kubectl get nodes -l kubernetes.io/arch=arm64
```

Clean up the demos:

```bash
kubectl delete -f examples/deployment-x86.yaml
kubectl delete -f examples/deployment-graviton.yaml
```

Use a multi-arch or arch-matching container image. The examples use the EKS `pause` image so Karpenter can schedule without pulling a single-arch app image.

## Layout

```text
terraform/
├── vpc.tf / eks.tf / karpenter.tf   # core POC
├── openvpn.tf / transit_gateway.tf  # optional extras (off in the sample above)
├── examples/                        # developer Deployments
└── bootstrap-oidc/                  # optional GitHub Actions OIDC roles
```
