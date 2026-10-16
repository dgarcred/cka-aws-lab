# ---- Requerido por el Makefile (make stop / make start) ----
# `terraform output -json instance_ids | jq -r '.[]'` espera una lista de IDs.
output "instance_ids" {
  description = "IDs de todas las instancias del cluster (master + workers)"
  value       = module.ec2.instance_ids
}

# ---- Nodos ----
output "master_nodes" {
  description = "Master(s): nombre => { id, public_ip, private_ip }"
  value       = module.ec2.master_nodes
}

output "worker_nodes" {
  description = "Workers: nombre => { id, public_ip, private_ip }"
  value       = module.ec2.worker_nodes
}

# ---- Red ----
output "vpc_id" {
  description = "ID de la VPC del laboratorio"
  value       = module.vpc.vpc_id
}

# ---- Ayudas de conexión ----
output "ssm_connect_hint" {
  description = "Cómo entrar a un nodo por SSM (no necesita clave SSH ni IP pública abierta)"
  value       = "aws ssm start-session --target <INSTANCE_ID>  (usa: make -s ... o los IDs de 'instance_ids')"
}

output "ssh_connect_hints" {
  description = "Comandos SSH por nodo (solo útil si has definido key_name y allowed_ssh_cidr)"
  value = var.key_name == null ? {} : {
    for name, node in module.ec2.all_nodes :
    name => "ssh -i ~/.ssh/${var.key_name}.pem ubuntu@${node.public_ip}"
  }
}
