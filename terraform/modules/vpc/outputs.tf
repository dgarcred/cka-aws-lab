output "vpc_id" {
  description = "ID de la VPC"
  value       = aws_vpc.this.id
}

output "public_subnet_id" {
  description = "ID de la subred publica"
  value       = aws_subnet.public.id
}

output "vpc_cidr_block" {
  description = "CIDR de la VPC"
  value       = aws_vpc.this.cidr_block
}
