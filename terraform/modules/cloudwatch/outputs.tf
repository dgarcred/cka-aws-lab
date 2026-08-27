output "log_group_name" {
  description = "Nombre del log group del cluster"
  value       = aws_cloudwatch_log_group.cluster.name
}
