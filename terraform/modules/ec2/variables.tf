variable "master_name" {
  description = "Base name for masters (e.g., cka-lab-dev-master)"
  type        = string
}

variable "worker_name" {
  description = "Base name for workers (e.g., cka-lab-dev-worker)"
  type        = string
}

variable "ami_id" {
  description = "AMI to use (Ubuntu)"
  type        = string
}

variable "master_count" {
  description = "Number of masters"
  type        = number
}

variable "master_instance_type" {
  description = "Instance type for masters"
  type        = string
}

variable "worker_count" {
  description = "Number of workers"
  type        = number
}

variable "worker_instance_type" {
  description = "Instance type for workers"
  type        = string
}

variable "subnet_id" {
  description = "Subnet where to launch the instances"
  type        = string
}

variable "security_group_ids" {
  description = "List of security group IDs to associate with the instances"
  type        = list(string)
}

variable "iam_instance_profile" {
  description = "Name of the instance profile"
  type        = string
}

variable "key_name" {
  description = "Key pair for SSH. null = no key (access via SSM)"
  type        = string
}

variable "kubernetes_version" {
  description = "Minor version of k8s for pkgs.k8s.io (e.g., v1.35)"
  type        = string
}

variable "root_volume_size" {
  description = "Size of the root volume in GiB"
  type        = number
}

variable "tags" {
  description = "Common tags"
  type        = map(string)
}
