variable "region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "eu-west-1"
}

variable "cluster_name" {
  description = "Name of the EKS cluster (also used for the VPC)."
  type        = string
  default     = "eks-gitops-dev"
}

variable "endpoint_public_access_cidrs" {
  description = "CIDRs allowed to reach the Kubernetes API. Narrow this to your office/VPN egress."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "admin_principal_arns" {
  description = "Extra IAM principals granted cluster-admin, e.g. [\"arn:aws:iam::123456789012:role/platform-admin\"]."
  type        = list(string)
  default     = []
}

variable "gitops_repo_url" {
  description = "Git URL of this repository, as Argo CD should clone it."
  type        = string
  default     = "https://github.com/your-org/eks-gitops-blueprint.git"
}

variable "gitops_revision" {
  description = "Branch, tag or commit Argo CD tracks."
  type        = string
  default     = "main"
}

variable "acme_email" {
  description = "Contact email for the Let's Encrypt account (must be a real, deliverable address)."
  type        = string
}
