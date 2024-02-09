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
    key          = "eks-gitops-blueprint/prod/terraform.tfstate"
    encrypt      = true
    use_lockfile = true # S3-native state locking, no DynamoDB table needed
  }
}

locals {
  environment = "prod"
}

provider "aws" {
  region = var.region

