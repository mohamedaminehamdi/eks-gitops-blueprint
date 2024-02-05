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

