terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.81"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"

  # Skip Local Zones / Wavelength zones; EKS node groups need regular AZs.
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 3)
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.17.0"

  name = var.name
  cidr = var.cidr
  azs  = local.azs

  # With a /16: three /20 private subnets (pods take VPC IPs with the VPC CNI, so size them
  # generously) and three /24 public subnets that only hold NAT gateways and load balancers.
  private_subnets = [for i in range(3) : cidrsubnet(var.cidr, 4, i)]
  public_subnets  = [for i in range(3) : cidrsubnet(var.cidr, 8, 48 + i)]

