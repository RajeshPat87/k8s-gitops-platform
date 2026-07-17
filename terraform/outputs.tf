output "cluster_name" {
  value = kind_cluster.this.name
}

output "kubeconfig_path" {
  description = "Merge or export this kubeconfig to talk to the cluster"
  value       = kind_cluster.this.kubeconfig_path
}

output "kubectl_context" {
  value = "kind-${kind_cluster.this.name}"
}
