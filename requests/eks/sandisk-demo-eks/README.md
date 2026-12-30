# EKS request: sandisk-demo-eks

Requested by `amitvaja-prama` from the Sandisk Developer Portal. Approver: `amitvaja-prama`.

## What was asked

| Setting | Value |
|---|---|
| Cluster name | `sandisk-demo-eks` |
| Environment | `dev` |
| Nodes | 2 x `m6a.large` (managed node group, AL2023) |
| Kubernetes version | `1.37` |
| Region | `us-east-1` |
| Network | private subnets of the demo VPC; API endpoint private + public limited to the allow-listed CIDRs |
| Tags | owner `amitvaja-prama`, business_unit `Corporate-IT`, department_name `Platform-Engineering`, department_number `1002`, application `platform-demo`, environment `dev` |

Estimated cost: EKS control plane about $73/month plus the nodes (m6a.large about $63/month each,
m6a.xlarge about $126/month each, AMD). The cost comment on the pull request has the exact estimate.

Built from `terraform-modules//modules/eks-cluster` at `v0.1.0`.

## How to connect

Your IAM principal needs an access entry on the cluster (the platform admin role has one).
From a machine whose public IP is in the allow-list:

```bash
aws eks update-kubeconfig --name sandisk-demo-eks --region us-east-1
kubectl get nodes
```

The cluster appears in the catalog as the Resource `sandisk-demo-eks-eks` about 2 minutes after merge.

Rebuilt for the demo after the teardown.
