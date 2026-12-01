# Innovate Inc. — Cloud Architecture (AWS)

Architectural design for Innovate Inc.’s web application: React SPA + Python/Flask REST API + PostgreSQL, targeting managed Kubernetes, strong security for sensitive user data, CI/CD, and a path from hundreds to millions of users.

**Cloud choice: Amazon Web Services (AWS)** — broad managed Kubernetes (EKS), mature RDS/Aurora PostgreSQL, ECR, and IAM/OIDC patterns that fit a small team growing into multi-account operations.

---

## 1. Cloud environment structure

Recommend **four AWS accounts** under AWS Organizations (plus optional Log Archive / Security later):

![Innovate Inc. — AWS Account Structure](./docs/02-account-structure.png)

| Account | Purpose |
|---|---|
| **Management** | Organizations, SCPs, billing, SSO (IAM Identity Center). No workloads. |
| **Shared / Platform** | CI/CD roles (OIDC), container registry (ECR), Terraform remote state (S3 + DynamoDB), shared networking artifacts if needed. |
| **Non-production** | Dev/staging EKS, non-prod RDS, lower blast radius for experiments. |
| **Production** | Production EKS, Aurora PostgreSQL, WAF, stricter SCPs. Sensitive user data lives here. |

**Why this layout**

- **Isolation:** Compromised non-prod credentials cannot mutate prod data stores; promote via CI/CD only.
- **Billing:** Clear cost attribution per environment; production budgets and alerts stay separate.
- **Management:** SCPs and SSO roles applied once at the OU level; least privilege per account; no workloads in the management account.
- **Startup-friendly:** Four accounts is enough isolation without a full enterprise landing zone on day one. Expand later (Log Archive, Security/Audit) when needed.

---

## 2. Network design

![Innovate Inc. — VPC Network Design (Production)](./docs/03-vpc-network.png)

### VPC layout (per workload account)

- **CIDR:** non-overlapping ranges (e.g. non-prod `10.20.0.0/16`, prod `10.30.0.0/16`).
- **AZs:** three Availability Zones.
- **Subnets**
  - **Public:** ALB, single NAT Gateway (HA NAT optional later); Internet Gateway.
  - **Private (app):** EKS nodes / Karpenter-provisioned capacity; no public IPs; IMDSv2.
  - **Private (data):** Aurora PostgreSQL — no internet route.
- **Egress:** private app subnets → NAT → IGW.
- **Ingress:** Internet → CloudFront (+ optional WAF) → ALB → Flask pods.
- **DNS:** Route 53 public hosted zone; private Route 53 later if needed.

### Network security

- Security groups as primary micro-segmentation (`ALB SG` → `EKS node/pod SG` → `Aurora SG` on 5432/TLS).
- Network ACLs kept simple (default allow within VPC).
- VPC Flow Logs → CloudWatch Logs / central S3.
- No public IPs on nodes or database.
---

## 3. High-level diagram (HLD)

![Innovate Inc. — Cloud Platform HLD (AWS)](./docs/01-platform-hld.png)

**Diagram 1 — platform HLD:** Users → CloudFront (SPA on S3 + `/api/*` to ALB) → EKS/Flask in private app subnets → Aurora PostgreSQL in private data subnets; Shared account holds ECR, GitHub Actions OIDC, and Terraform state; non-prod shown as a dashed growth path.

**Diagram 2 — account structure:** see [section 1](#1-cloud-environment-structure) (`docs/02-account-structure.png`).

**Diagram 3 — VPC network:** see [section 2](#2-network-design) (`docs/03-vpc-network.png`).

**Diagram 4 — EKS compute:** see [section 4](#4-compute-platform-eks) (`docs/04-eks-compute.png`).

**Diagram 5 — CI/CD & containers:** see [Containerization & delivery](#containerization--delivery) (`docs/05-cicd-containers.png`).

**Diagram 6 — Database:** see [section 5](#5-database-postgresql) (`docs/06-database-aurora.png`).

---

## 4. Compute platform (EKS)

![Innovate Inc. — EKS Compute Platform](./docs/04-eks-compute.png)

### Cluster

- **Amazon EKS** (current supported Kubernetes minor), private API endpoint preferred; public endpoint restricted by CIDR if temporary admin access is required.
- **Add-ons:** VPC CNI, CoreDNS, kube-proxy, EBS CSI, AWS Load Balancer Controller, Metrics Server.
- **Recommendation:** **Karpenter** for app node provisioning — faster scale-out, better Spot utilization in non-prod, simpler than many Managed Node Group shapes.

### Node strategy

| Pool | Role | Instance posture |
|---|---|---|
| **Bootstrap / system** | Karpenter, CoreDNS, LB controller, metrics-server | Small On-Demand MNG; taint `CriticalAddonsOnly` |
| **x86 / amd64** | Legacy or amd64-only images | Karpenter NodePool; Spot in non-prod, On-Demand in prod |
| **Graviton / arm64** | Flask API (preferred) | Karpenter NodePool; same capacity policy; better price/performance |

- **Resource allocation:** Requests/limits on every container; PDBs; HPA on CPU/RPS; Karpenter CPU/memory limits per NodePool.
- **Scaling:** HPA scales pods → Pending pods → Karpenter launches matching arch → consolidation on scale-down.

### Containerization & delivery

![Innovate Inc. — Containerization & CI/CD](./docs/05-cicd-containers.png)

1. **Build:** Multi-stage Dockerfiles; multi-arch (`linux/amd64`, `linux/arm64`) via GitHub Actions + `buildx`.
2. **Registry:** Amazon ECR in Shared account; image scanning on push; immutable tags (`git sha`).
3. **Deploy:** GitHub Actions OIDC → account-scoped IAM roles → `helm upgrade` (Argo CD optional later). Promote `PR → main → non-prod → approval → prod`. SPA: build → S3 → CloudFront invalidate.
4. **Runtime:** Non-root containers; secrets via AWS Secrets Manager + IRSA / Pod Identity (not plain K8s Secrets for DB passwords).

---

## 5. Database (PostgreSQL)

![Innovate Inc. — Database Architecture (Aurora PostgreSQL)](./docs/06-database-aurora.png)

**Service: Amazon Aurora PostgreSQL** (Serverless v2 early; provisioned/`db.r6g` as load grows) — not self-managed Postgres on EKS.

| Concern | Approach |
|---|---|
| **Why Aurora** | Managed PostgreSQL-compatible engine, storage autoscaling, fast failover, PITR — better for sensitive data than Postgres on EKS. |
| **HA** | Multi-AZ writer + reader; failover typically &lt; 1–2 minutes; optional extra readers later. |
| **Backups** | Continuous automated backups + PITR (7–35 days); manual snapshots before major changes. |
| **DR** | Phase 1: in-region Multi-AZ + PITR. Phase 2: cross-region snapshot copy or Aurora Global Database. |
| **Security** | Private data subnets (no internet); SG allow 5432/TLS only from EKS app SG; KMS at rest; TLS in transit; Secrets Manager + IRSA. |
| **Early stage** | Aurora Serverless v2 for low idle cost at hundreds of users/day. |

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
