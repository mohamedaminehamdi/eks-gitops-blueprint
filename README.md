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

  boot -->|helm_release| argocd(("Argo CD"))
  argocd -->|syncs| root["gitops/bootstrap<br/>(root app-of-apps)"]
  root -->|wave 0| platform["gitops/platform"]
  root -->|wave 1| config["ClusterIssuer<br/>ClusterSecretStore"]
  root -->|wave 2| app["gitops/apps/sample-api<br/>overlays/{env}"]

  platform --> addons["ingress-nginx<br/>cert-manager<br/>external-secrets<br/>kube-prometheus-stack<br/>metrics-server"]
  esoiam -. Pod Identity .-> addons
  addons -. reads .-> sm[("AWS Secrets Manager<br/>{env}/*")]
```

| Layer | Managed by | What |
|---|---|---|
| Network | Terraform | VPC across 3 AZs, private subnets for nodes/pods, public subnets for NAT and load balancers, subnet tags for Service type `LoadBalancer` discovery |
| Cluster | Terraform | EKS 1.30, one managed node group (AL2023), access entries (no `aws-auth`), OIDC provider (IRSA) and the Pod Identity agent |
| IAM | Terraform | Read-only role for External Secrets, limited to `arn:aws:secretsmanager:*:*:secret:<env>/*` |
| Handoff | Terraform | Argo CD (chart 7.7.10) and one root Application pointing at `gitops/bootstrap` |
| Platform | Argo CD | ingress-nginx 4.11.3 (NLB), cert-manager v1.16.2, external-secrets 0.10.7, kube-prometheus-stack 66.3.1, metrics-server 3.12.2 |
| Workloads | Argo CD | `sample-api` (podinfo) with Deployment, Service, Ingress + TLS, HPA, PDB and an ExternalSecret |

## Prerequisites

- An AWS account and credentials allowed to create VPC, EKS, IAM and S3 objects
- An S3 bucket for Terraform state (versioning on)
- Terraform >= 1.10, AWS CLI v2, kubectl
- A fork of this repository that Argo CD can read (public, or add repository credentials in Argo CD)
- A DNS zone you control for the ingress hostnames
- For `make check` only: helm, tflint and kubeconform

## Quickstart

1. **Point the manifests at your domain.** Replace the `example.com` hosts in
   `gitops/apps/sample-api/overlays/*/kustomization.yaml`, commit and push to your fork.

2. **Set environment-specific values** in `terraform/envs/dev/terraform.tfvars` (gitignored):

   ```hcl
   acme_email      = "platform-team@your-domain.example"  # must be a real address for Let's Encrypt
   gitops_repo_url = "https://github.com/<you>/eks-gitops-blueprint.git"
   # admin_principal_arns = ["arn:aws:iam::123456789012:role/platform-admin"]
   ```

   For `prod`, `endpoint_public_access_cidrs` is also required and may not be `0.0.0.0/0`.

3. **Provision** (about 20 minutes):

   ```sh
   make init  ENV=dev TF_STATE_BUCKET=my-tf-state-bucket AWS_REGION=eu-west-1
   make plan  ENV=dev
   make apply ENV=dev
   make kubeconfig ENV=dev
   kubectl -n argocd get applications
   ```

4. **Create the app secret.** The ExternalSecret reads `dev/sample-api` and exposes every
   JSON key as an environment variable. podinfo shows this one on its home page:

   ```sh
   aws secretsmanager create-secret --name dev/sample-api \
     --secret-string '{"PODINFO_UI_MESSAGE":"Hello from Secrets Manager"}'
   ```

5. **Wire DNS.** Create a CNAME for your dev host to the NLB hostname, then cert-manager
   completes the HTTP-01 challenge and issues the certificate:

   ```sh
   kubectl -n ingress-nginx get svc ingress-nginx-controller \
     -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
   ```

6. **Look around.**

   ```sh
   # Argo CD UI on https://localhost:8080, user "admin"
   kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
   kubectl -n argocd port-forward svc/argocd-server 8080:443

   # Grafana on http://localhost:3000 (chart default login admin / prom-operator; change it)
   kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
   ```

**Teardown:** `make destroy ENV=dev`. It deletes the root Application first so Argo CD
cascades the deletion and the NLB is released before Terraform removes the VPC.

## Repository layout

```
.
├── .github/workflows/ci.yml        # fmt, validate, tflint, kustomize + kubeconform
├── Makefile                        # same checks locally, plus init/plan/apply/destroy
├── terraform
│   ├── modules
│   │   ├── vpc                     # terraform-aws-modules/vpc 5.17.x
│   │   ├── eks                     # terraform-aws-modules/eks 20.31.x
│   │   ├── external-secrets-irsa   # IAM role + Pod Identity association
│   │   └── argocd-bootstrap        # argo-cd chart + root Application
│   └── envs
│       ├── dev                     # Spot nodes, single NAT gateway
│       └── prod                    # On-demand nodes, NAT per AZ, restricted API endpoint
└── gitops
    ├── bootstrap                   # root app-of-apps (small Helm chart)
    ├── platform                    # one Argo CD Application per add-on, pinned chart versions
    └── apps/sample-api
        ├── base                    # Deployment, HPA, PDB, Service, Ingress, ExternalSecret
        └── overlays/{dev,prod}     # replicas, hostnames, secret paths, image tag
```

## Design decisions

- **Terraform stops at the root Application.** In-cluster add-ons are not `helm_release`
  resources, so there is exactly one owner per object and no drift between a Terraform
  state and what Argo CD reconciles. The root Application is created through the
  `argocd-apps` chart, so `terraform plan` never needs a reachable cluster or CRDs.
- **The bootstrap app is a tiny Helm chart.** It is the single entry point for cluster
  facts (`environment`, `awsRegion`, `acmeEmail`), passed by Terraform via
  `helm.valuesObject`. Everything below it stays plain YAML and Kustomize.
- **Pod Identity rather than an IRSA annotation.** The External Secrets role trusts both
  the cluster OIDC provider and `pods.eks.amazonaws.com`, but the blueprint binds it with an
  `aws_eks_pod_identity_association`. No account ID or role ARN ends up in Git, and the same
  manifests work in every account.
- **One secret prefix per environment.** The IAM policy only allows reading
  `<env>/*`, so a dev cluster cannot read prod secrets even in a shared account.
- **Sync waves that actually wait.** Argo CD stopped reporting health for `Application`
  resources in 1.8. The bootstrap module restores it with a Lua health check, so wave 1
  (ClusterIssuer, ClusterSecretStore) waits until the add-ons in wave 0 are healthy and
  their CRDs exist. `SkipDryRunOnMissingResource` covers the very first sync.
- **Access entries only.** `authentication_mode = "API"`; cluster admins are a Terraform
  list, not a hand-edited `aws-auth` ConfigMap.
- **Directory per environment, not workspaces.** Dev and prod differ visibly in code (node
  capacity type, NAT layout, API CIDRs) and have separate state keys. Prod refuses an API
  endpoint open to `0.0.0.0/0`.
- **Pinned everything.** Modules and providers are pinned to a minor version and the lock
  files carry Linux and macOS hashes; chart versions are exact in each Application.
- **Workloads that survive maintenance.** The HPA owns the replica count (the Deployment
  has none, so Argo CD never fights it), the PDB uses `maxUnavailable: 1` so a one-replica
  dev deployment never blocks node drains, and pods spread across zones.
- **State locking without DynamoDB.** The S3 backend uses native lock files
  (`use_lockfile`), and the bucket and region are passed at init so no account details are
  committed.

## Local checks

`make check` runs what CI runs: `terraform fmt -check`, `init -backend=false` + `validate`
per environment, tflint (with the AWS ruleset, following the local modules), and
`kubectl kustomize` + kubeconform for each overlay, the platform Applications and the
rendered bootstrap chart (CRDs validated against the community CRDs catalog).

## Roadmap

- Renovate for chart, module and provider bumps
- AWS Load Balancer Controller and external-dns to automate DNS records
- EBS CSI driver for persistent Prometheus storage, Karpenter for node autoscaling
- Argo CD SSO and per-team AppProjects; ApplicationSets for multi-cluster
- Kyverno policies and default-deny NetworkPolicies

## License

[MIT](LICENSE)
