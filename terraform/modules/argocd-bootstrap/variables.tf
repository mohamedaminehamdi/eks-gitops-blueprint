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

