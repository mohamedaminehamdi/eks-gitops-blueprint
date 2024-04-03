variable "namespace" {
  description = "Namespace Argo CD is installed into."
  type        = string
  default     = "argocd"
}

variable "argocd_chart_version" {
  description = "Version of the argo-cd Helm chart."
  type        = string
  default     = "7.7.10"
}

variable "argocd_apps_chart_version" {
  description = "Version of the argocd-apps Helm chart used to create the root Application."
  type        = string
  default     = "2.0.2"
}

variable "repo_url" {
  description = "Git repository Argo CD syncs from (this repository)."
  type        = string
}

variable "target_revision" {
  description = "Branch, tag or commit of repo_url to track."
  type        = string
  default     = "main"
}

variable "bootstrap_values" {
  description = "Cluster facts passed to the gitops/bootstrap chart (environment, awsRegion, acmeEmail)."
  type        = map(string)
}
