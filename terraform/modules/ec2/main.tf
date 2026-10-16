locals {
  # cluster instances with for_each (stable keys per instance, better than count).
  masters = {
    for i in range(var.master_count) :
    "${var.master_name}-${i + 1}" => {
      role          = "master"
      instance_type = var.master_instance_type
    }
  }

  workers = {
    for i in range(var.worker_count) :
    "${var.worker_name}-${i + 1}" => {
      role          = "worker"
      instance_type = var.worker_instance_type
    }
  }

  nodes = merge(local.masters, local.workers)
}

resource "aws_instance" "node" {
  for_each = local.nodes

  ami                         = var.ami_id
  instance_type               = each.value.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = var.security_group_ids
  iam_instance_profile        = var.iam_instance_profile
  key_name                    = var.key_name
  associate_public_ip_address = true

  # Bootstrap: pre-requisites + containerd + kubeadm/kubelet/kubectl.
  # kubeadm init/join manual execution (CKA practice).
  user_data = templatefile("${path.module}/templates/user_data.sh.tftpl", {
    node_name          = each.key
    kubernetes_version = var.kubernetes_version
  })
  # If you change the Kubernetes version or the script, recreate the instance:
  user_data_replace_on_change = true

  root_block_device {
    volume_size = var.root_volume_size
    volume_type = "gp3"
    encrypted   = true
  }

  # IMDSv2 mandatory (good security practice)
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tags = merge(var.tags, {
    Name = each.key
    Role = each.value.role
  })
}
