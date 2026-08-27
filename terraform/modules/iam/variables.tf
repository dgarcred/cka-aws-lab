variable "name_prefix" {
  description = "Prefijo de nombre para los recursos"
  type        = string
}

variable "tags" {
  description = "Tags comunes"
  type        = map(string)
}
