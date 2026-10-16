# Plain list of IDs -> the one consumed by the Makefile (make stop/start)
output "instance_ids" {
  description = "IDs of all instances"
  value       = [for node in aws_instance.node : node.id]
}

output "master_nodes" {
  description = "Masters: name => { id, public_ip, private_ip }"
  value = {
    for name in keys(local.masters) :
    name => {
      id         = aws_instance.node[name].id
      public_ip  = aws_instance.node[name].public_ip
      private_ip = aws_instance.node[name].private_ip
    }
  }
}

output "worker_nodes" {
  description = "Workers: name => { id, public_ip, private_ip }"
  value = {
    for name in keys(local.workers) :
    name => {
      id         = aws_instance.node[name].id
      public_ip  = aws_instance.node[name].public_ip
      private_ip = aws_instance.node[name].private_ip
    }
  }
}

output "all_nodes" {
  description = "All nodes: name => { id, public_ip, private_ip, role }"
  value = {
    for name, node in aws_instance.node :
    name => {
      id         = node.id
      public_ip  = node.public_ip
      private_ip = node.private_ip
      role       = node.tags["Role"]
    }
  }
}
