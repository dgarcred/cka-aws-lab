output "cluster_sg_id" {
  description = "ID del security group del cluster"
  value       = aws_security_group.cluster.id
}
