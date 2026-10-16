output "instance_profile_name" {
  description = "Nombre del instance profile a asociar a las EC2"
  value       = aws_iam_instance_profile.node.name
}

output "role_arn" {
  description = "ARN del rol de los nodos"
  value       = aws_iam_role.node.arn
}

output "role_name" {
  description = "Nombre del rol de los nodos"
  value       = aws_iam_role.node.name
}
