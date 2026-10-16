variable "name_prefix" {
  description = "Prefijo de nombre para los recursos"
  type        = string
}

variable "enable_cloudwatch" {
  description = "Si true, adjunta CloudWatchAgentServerPolicy al rol"
  type        = bool
}

variable "tags" {
  description = "Tags comunes"
  type        = map(string)
}
