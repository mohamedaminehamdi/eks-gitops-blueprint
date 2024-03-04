variable "cluster_name" {
  description = "EKS cluster the role is used from. Also prefixes the role name."
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the cluster OIDC provider (IRSA trust)."
  type        = string
}

variable "secrets_prefix" {
  description = "Secrets Manager name prefix the controller may read: <prefix>/*."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_+=.@-]+$", var.secrets_prefix))
    error_message = "The secrets_prefix must be a non-empty secret name segment without '/' or wildcards."
  }
}

variable "namespace" {
  description = "Namespace of the External Secrets Operator service account."
  type        = string
  default     = "external-secrets"
}

variable "service_account" {
  description = "Name of the External Secrets Operator service account (pinned in gitops/platform/external-secrets.yaml)."
  type        = string
  default     = "external-secrets"
}
