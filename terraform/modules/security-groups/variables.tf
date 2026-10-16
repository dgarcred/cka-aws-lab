variable "name_prefix" {
  description = "Prefijo de nombre para los recursos"
  type        = string
}

variable "vpc_id" {
  description = "ID de la VPC donde crear el SG"
  type        = string
}

variable "allowed_ssh_cidr" {
  description = "CIDR permitido para SSH. null = no se crea la regla"
  type        = string
}

variable "allowed_api_cidr" {
  description = "CIDR permitido para el API server 6443. null = no se crea la regla"
  type        = string
}

variable "allowed_nodeport_cidrs" {
  description = "CIDRs permitidos para NodePort Services 30000-32767. null = no se crea la regla"
  type        = list(string)
}

variable "tags" {
  description = "Tags comunes"
  type        = map(string)
}
