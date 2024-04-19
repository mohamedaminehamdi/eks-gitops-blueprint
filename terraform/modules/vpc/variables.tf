variable "name" {
  description = "Name of the VPC and prefix for its resources."
  type        = string
}

variable "cidr" {
  description = "VPC CIDR block. Must be a /16 for the subnet layout in main.tf."
  type        = string

  validation {
    condition     = endswith(var.cidr, "/16")
    error_message = "The cidr must be a /16 block."
  }
}

variable "cluster_name" {
  description = "EKS cluster name, used for the kubernetes.io/cluster/<name> subnet tag."
  type        = string
}

variable "single_nat_gateway" {
  description = "Use one shared NAT gateway (cheap, single-AZ egress) instead of one per AZ."
  type        = bool
  default     = false
}
