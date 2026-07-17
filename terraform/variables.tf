variable "cluster_name" {
  description = "Name of the kind cluster"
  type        = string
  default     = "gitops-platform"
}

variable "node_image" {
  description = "kind node image (pins Kubernetes version)"
  type        = string
  default     = "kindest/node:v1.30.0"
}

variable "worker_count" {
  description = "Number of worker nodes"
  type        = number
  default     = 2
}
