variable "name_prefix" {
  description = "Prefijo de nombre para los recursos"
  type        = string
}

variable "instance_ids" {
  description = "IDs de instancias a monitorizar"
  type        = list(string)
}

variable "log_retention_days" {
  description = "Retencion del log group en dias"
  type        = number
}

variable "tags" {
  description = "Tags comunes"
  type        = map(string)
}
