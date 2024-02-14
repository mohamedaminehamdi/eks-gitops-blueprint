variable "region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "eu-west-1"
}

variable "cluster_name" {
  description = "Name of the EKS cluster (also used for the VPC)."
  type        = string
  default     = "eks-gitops-prod"
}

variable "endpoint_public_access_cidrs" {
  description = "CIDRs allowed to reach the Kubernetes API, e.g. your office/VPN egress. No default in prod on purpose."
  type        = list(string)

  validation {
    condition     = !contains(var.endpoint_public_access_cidrs, "0.0.0.0/0")
    error_message = "The prod API endpoint must not be open to 0.0.0.0/0."
  }
}

