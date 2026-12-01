# Innovate Inc. — Cloud Architecture (AWS)

Architectural design for Innovate Inc.’s web application: React SPA + Python/Flask REST API + PostgreSQL, targeting managed Kubernetes, strong security for sensitive user data, CI/CD, and a path from hundreds to millions of users.

**Cloud choice: Amazon Web Services (AWS)** — broad managed Kubernetes (EKS), mature RDS/Aurora PostgreSQL, ECR, and IAM/OIDC patterns that fit a small team growing into multi-account operations.

---

## 1. Cloud environment structure

Recommend **four AWS accounts** under AWS Organizations (plus optional Log Archive later):

| Account | Purpose |
|---|---|
| **Management** | Organizations, SCPs, billing, SSO (IAM Identity Center). No workloads. |
| **Shared / Platform** | CI/CD roles (OIDC), container registry (ECR), Terraform remote state (S3 + DynamoDB), shared networking artifacts if needed. |
| **Non-production** | Dev/staging EKS, non-prod RDS, lower blast radius for experiments. |
| **Production** | Production EKS, Aurora PostgreSQL, WAF, stricter SCPs. |

**Why this layout**

- **Isolation:** Compromised non-prod credentials cannot mutate prod data stores.
- **Billing:** Clear cost attribution per environment; production budgets and alerts stay separate.
- **Management:** SCPs and SSO roles applied once at the OU level; least privilege per account.
- **Startup-friendly:** Four accounts is enough isolation without the overhead of a full enterprise landing zone on day one. Expand later (security tooling, log archive, sandbox) when headcount and compliance demand it.

```text
AWS Organizations
├── Management
└── Workloads OU
    ├── Shared / Platform
    ├── Non-production
    └── Production
```

---

## 2. Network design

### VPC layout (per workload account)

- **CIDR:** non-overlapping ranges (e.g. non-prod `10.20.0.0/16`, prod `10.30.0.0/16`).
- **AZs:** three Availability Zones.
- **Subnets**
  - **Public:** NAT Gateways, Application Load Balancer (ALB), optional bastion (prefer SSM Session Manager instead).
  - **Private (app):** EKS nodes / Karpenter-provisioned capacity.
  - **Private (data):** Aurora PostgreSQL, ElastiCache if introduced later — no internet route.
- **Egress:** NAT Gateway (or NAT instances later for cost) from private app subnets only.
- **Ingress:** Internet → CloudFront (SPA + API edge) → ALB in public subnets → Kubernetes Ingress / AWS Load Balancer Controller → Services.
- **DNS:** Route 53 public hosted zone; private Route 53 for internal service discovery if needed.

### Network security

- Security groups as primary micro-segmentation (ALB → node/pod SG → RDS SG).
- Network ACLs kept simple (default allow within VPC); tighten only where compliance requires.
- VPC Flow Logs → CloudWatch Logs / S3 in Shared account.
- No public IPs on nodes or database; IMDSv2 required on instances.
- Optional: AWS WAF on CloudFront/ALB for OWASP-style rules; GuardDuty + Security Hub in each account.

---

## 3. High-level diagram (HLD)

```mermaid
flowchart TB
  users([Users]) --> cf[CloudFront<br/>SPA + API edge / WAF]
  cf --> s3[(S3<br/>React static assets)]
  cf --> alb[ALB<br/>public subnets]

  subgraph prod [Production Account]
    subgraph vpc [VPC · 3 AZs]
      alb --> ingress[AWS LB Controller<br/>Ingress]
      ingress --> api[EKS · Flask API pods]
      api --> rds[(Aurora PostgreSQL<br/>Multi-AZ)]
      api --> ecr_pull[Pull images]
    end
  end

  subgraph shared [Shared / Platform Account]
    ecr[(Amazon ECR)]
    state[(S3 + DynamoDB<br/>Terraform state)]
    gha[GitHub Actions<br/>OIDC → IAM roles]
  end

  gha --> ecr
  gha --> api
  ecr_pull --> ecr
  gh[GitHub<br/>CI/CD] --> gha
```

Environment topology (non-prod mirrors prod at smaller scale; no production data copies without scrubbing):

```mermaid
flowchart LR
  subgraph org [AWS Organizations]
    mgmt[Management]
    shared[Shared / Platform]
    nonprod[Non-production]
    prod[Production]
  end
  mgmt -->|SCPs / SSO| shared
  mgmt --> nonprod
  mgmt --> prod
  shared -->|ECR · state · OIDC roles| nonprod
  shared --> prod
```

---

## 4. Compute platform (EKS)

### Cluster

- **Amazon EKS** (current supported Kubernetes minor), private API endpoint preferred; public endpoint restricted by CIDR if temporary admin access is required.
- **Add-ons:** VPC CNI, CoreDNS, kube-proxy, EBS CSI, AWS Load Balancer Controller, Metrics Server, Cluster Autoscaler **or Karpenter**.
- **Recommendation for Innovate Inc.:** **Karpenter** for node provisioning — faster scale-out, better Spot utilization, and simpler than managing many Managed Node Group shapes as traffic grows.

### Node strategy

| Pool | Role | Instance posture |
|---|---|---|
| **Bootstrap / system** | Core add-ons, Karpenter controller | Small On-Demand Managed Node Group (or Fargate for controllers only) |
| **General app (amd64)** | Legacy/x86 images if any | Spot-first via Karpenter NodePool |
| **Graviton app (arm64)** | Flask API (multi-arch images) | Spot + On-Demand fallback, ARM (`m7g` / `c7g` family) |

- **Resource allocation:** Requests/limits on every Deployment; Pod Disruption Budgets for API; HPA on CPU/RPS; Karpenter CPU/memory limits per NodePool to cap spend.
- **Cost:** Prefer Graviton + Spot for stateless API; keep DB and control plane On-Demand.

### Containerization & delivery

1. **Build:** Multi-stage Dockerfiles; multi-arch (`linux/amd64`, `linux/arm64`) via GitHub Actions + `buildx`.
2. **Registry:** Amazon ECR in Shared account; image scanning on push; immutable tags (`git sha`).
3. **Deploy:** GitHub Actions OIDC → account-scoped IAM roles → `helm upgrade` / GitOps (Argo CD optional as the team grows). Promote `dev → staging → prod` with environment protection rules.
4. **Runtime:** Non-root containers, read-only root filesystem where feasible, secrets via AWS Secrets Manager + External Secrets Operator (not plain K8s Secrets for DB passwords).

---

## 5. Database (PostgreSQL)

**Service: Amazon Aurora PostgreSQL (provisioned or Aurora Serverless v2)**

| Concern | Approach |
|---|---|
| **Why Aurora** | Managed PostgreSQL-compatible engine, storage autoscaling, fast failover, PITR — better fit than self-managed Postgres on EKS for sensitive data. |
| **HA** | Multi-AZ writer + reader; app uses reader endpoint for read-heavy paths when ready. |
| **Backups** | Continuous Aurora backups + PITR; retention aligned to RPO (e.g. 7–35 days). Snapshot copy to another region when DR is formalized. |
| **DR** | Document RPO/RTO; start with in-region Multi-AZ; add Aurora Global Database when multi-region latency/DR justifies cost. |
| **Security** | Private subnets only; SG allow from EKS node/pod SG; encryption at rest (KMS CMK); TLS in transit; IAM auth optional; credentials in Secrets Manager with rotation. |
| **Early stage** | Aurora Serverless v2 minimizes idle cost while traffic is still low; scale up capacity units as growth materializes. |

---

## 6. Security & compliance (cross-cutting)

- Sensitive PII: encrypt everywhere; least-privilege IAM; no long-lived access keys for CI (OIDC only).
- Central CloudTrail in Shared/Management; config rules for public S3/RDS.
- WAF + rate limiting at the edge; Cognito or external IdP for user auth (app-level) as product requirements dictate.
- Regular dependency and image CVE scanning in CI; fail builds on critical findings.

---

## 7. CI/CD (target state)

```text
PR → lint/test/build → push image to ECR (non-prod)
     → terraform plan (OIDC)
main → deploy non-prod → manual approval → deploy prod
```

GitHub Environments (`nonprod` / `prod`) with required reviewers for production apply/deploy.

---

## 8. Cost & growth path

| Phase | Focus |
|---|---|
| **Now (hundreds of users)** | Single region; Aurora Serverless v2; Karpenter Spot/Graviton; CloudFront + S3 for SPA; one non-prod + one prod account. |
| **Growth** | HPA + Karpenter limits; read replicas; caching (ElastiCache); stricter SCPs; dedicated security tooling account. |
| **Scale (millions)** | Multi-region reads / Global Database; CDN-heavy API caching where safe; service split (API gateway / mesh) only when monolith boundaries hurt. |

---

## Summary

Innovate Inc. should start on **AWS** with a **small multi-account Organization**, **private multi-AZ VPCs**, **EKS + Karpenter (Spot/Graviton)**, **Aurora PostgreSQL**, **ECR + GitHub Actions OIDC**, and **CloudFront** for the SPA — secure and cost-aware at low traffic, without redesigning the platform when usage grows.
