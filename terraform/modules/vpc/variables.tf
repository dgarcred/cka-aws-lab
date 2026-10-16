variable "name_prefix" {
  description = "Prefijo de nombre para los recursos (ej. cka-lab-dev)"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR de la VPC"
  type        = string
}

variable "public_subnet_cidr" {
  description = "CIDR de la subred publica"
  type        = string
}

variable "availability_zone" {
  description = "AZ donde crear la subred publica"
  type        = string
}

variable "tags" {
  description = "Tags comunes"
  type        = map(string)
}
