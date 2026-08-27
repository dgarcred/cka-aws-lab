# vpc
output "vpc_id" {
  description = "ID de la VPC del laboratorio"
  value       = module.vpc.vpc_id
}
