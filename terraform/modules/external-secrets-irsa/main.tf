terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.81"
    }
  }
}

locals {
  # "oidc.eks.<region>.amazonaws.com/id/<id>", the prefix of the token claims.
  oidc_issuer = element(split("oidc-provider/", var.oidc_provider_arn), 1)
}

data "aws_iam_policy_document" "trust" {
  # IRSA: a token projected into the service account, exchanged via the cluster OIDC provider.
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

