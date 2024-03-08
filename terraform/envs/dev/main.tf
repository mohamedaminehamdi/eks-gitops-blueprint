terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.82.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.16.1"
    }
    # Used inside the upstream EKS module; pinned here so upgrades are deliberate.
    cloudinit = {
      source  = "hashicorp/cloudinit"
      version = "~> 2.3.5"
    }
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2.3"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.12.1"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0.6"
    }
  }

  # Partial configuration: bucket and region are supplied at init time so no account details
  # are committed. See `make init` or:
  #   terraform init -backend-config="bucket=<state-bucket>" -backend-config="region=<region>"
  backend "s3" {
    key          = "eks-gitops-blueprint/dev/terraform.tfstate"
    encrypt      = true
    use_lockfile = true # S3-native state locking, no DynamoDB table needed
  }
}

locals {
  environment = "dev"
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "eks-gitops-blueprint"
      Environment = local.environment
      ManagedBy   = "terraform"
    }
  }
}

provider "helm" {
  kubernetes {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)

    exec {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", module.eks.cluster_name, "--region", var.region]
    }
  }
}

module "vpc" {
  source = "../../modules/vpc"

  name         = var.cluster_name
  cluster_name = var.cluster_name
  cidr         = "10.10.0.0/16"

  # One NAT gateway is enough for dev; prod runs one per AZ.
  single_nat_gateway = true
}

module "eks" {
  source = "../../modules/eks"

  cluster_name                 = var.cluster_name
  vpc_id                       = module.vpc.vpc_id
  subnet_ids                   = module.vpc.private_subnet_ids
  endpoint_public_access_cidrs = var.endpoint_public_access_cidrs
  admin_principal_arns         = var.admin_principal_arns

  # Spot across two equivalent instance types keeps dev cheap and interruptions rare.
  node_instance_types = ["t3.large", "t3a.large"]
  node_capacity_type  = "SPOT"
  node_min_size       = 2
  node_max_size       = 4
  node_desired_size   = 2
}

module "external_secrets_irsa" {
  source = "../../modules/external-secrets-irsa"

  cluster_name      = module.eks.cluster_name
  oidc_provider_arn = module.eks.oidc_provider_arn
  secrets_prefix    = local.environment
}

module "argocd" {
  source = "../../modules/argocd-bootstrap"

  repo_url        = var.gitops_repo_url
  target_revision = var.gitops_revision

  bootstrap_values = {
    environment = local.environment
    awsRegion   = var.region
    acmeEmail   = var.acme_email
  }

  # Nodes must exist for Argo CD to schedule, and the Pod Identity association must exist
  # before the External Secrets controller pods start.
  depends_on = [module.eks, module.external_secrets_irsa]
}
