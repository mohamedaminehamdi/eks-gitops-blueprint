# eks-gitops-blueprint

A production-style Amazon EKS platform you can stand up in one `terraform apply`:
Terraform builds the network, the cluster and the IAM it needs, installs Argo CD, and
hands over to Git. From that point on, every add-on and workload on the cluster is
reconciled by Argo CD from this repository using the app-of-apps pattern.

**Why:** most EKS setups end up with Terraform, Helm CLI runs and `kubectl apply` all
owning bits of the same cluster. This blueprint draws one hard line: Terraform owns AWS
resources, Git (through Argo CD) owns everything inside Kubernetes. The only thing that
crosses the line is a single root Application with a handful of cluster facts.

## Architecture

```mermaid
flowchart LR
  subgraph tf["Terraform: terraform/envs/{env}"]
    vpc["vpc<br/>3 AZs, public + private subnets"] --> eks["eks<br/>EKS 1.30, managed nodes,<br/>access entries, IRSA + Pod Identity"]
    eks --> esoiam["external-secrets-irsa<br/>IAM role: secret:{env}/*"]
    eks --> boot["argocd-bootstrap<br/>argo-cd chart + root Application"]
  end

