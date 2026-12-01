# Opsfleet Tech Assignment

```text
.
├── architecture/   # Innovate Inc. cloud architecture design (AWS)
└── terraform/      # EKS + Karpenter POC (Spot / Graviton)
```

## Technical POC — EKS + Karpenter (Graviton & Spot)

![Opsfleet EKS + Karpenter POC](./terraform/docs/architecture.png)

Terraform under [`terraform/`](./terraform/) creates a dedicated VPC, EKS, and Karpenter NodePools for **x86** and **Graviton (arm64)** with Spot in non-critical envs. Details and developer examples: [`terraform/README.md`](./terraform/README.md).

| Path | What it covers |
|---|---|
| [`terraform/`](./terraform/) | VPC + EKS + Karpenter (x86 & Graviton Spot) |
| [`architecture/`](./architecture/) | Innovate Inc. design (AWS) + [platform HLD](./architecture/docs/01-platform-hld.png) |
