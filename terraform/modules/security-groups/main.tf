resource "aws_security_group" "cluster" {
  name_prefix = "${var.name_prefix}-cluster-"
  description = "Kubernetes cluster nodes - CKA lab"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = "${var.name_prefix}-cluster-sg" })

  lifecycle {
    create_before_destroy = true
  }
}

# All traffic between nodes within the same Security Group (control plane <-> workers, pod-to-pod, CNI, etc.).
resource "aws_vpc_security_group_ingress_rule" "node_to_node" {
  security_group_id            = aws_security_group.cluster.id
  referenced_security_group_id = aws_security_group.cluster.id
  ip_protocol                  = "-1"
  description                  = "Allow all traffic between cluster nodes"
}

# SSH from your IP (only if allowed_ssh_cidr != null)
resource "aws_vpc_security_group_ingress_rule" "ssh" {
  count = var.allowed_ssh_cidr == null ? 0 : 1

  security_group_id = aws_security_group.cluster.id
  cidr_ipv4         = var.allowed_ssh_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
  description       = "SSH from admin IP"
}

# API server (6443) from your IP for remote kubectl access (only if allowed_api_cidr != null)
resource "aws_vpc_security_group_ingress_rule" "api" {
  count = var.allowed_api_cidr == null ? 0 : 1

  security_group_id = aws_security_group.cluster.id
  cidr_ipv4         = var.allowed_api_cidr
  from_port         = 6443
  to_port           = 6443
  ip_protocol       = "tcp"
  description       = "Kubernetes API server from admin IP"
}

# NodePort Services (30000-32767) from your IP for remote access to NodePort services (only if allowed_nodeport_cidrs != null)
resource "aws_vpc_security_group_ingress_rule" "nodeport" {
  for_each = toset(var.allowed_nodeport_cidrs)

  security_group_id = aws_security_group.cluster.id
  cidr_ipv4         = each.value
  from_port         = 30000
  to_port           = 32767
  ip_protocol       = "tcp"
  description       = "Kubernetes NodePort Services from admin IP"
}

# Open egress (download containerd, kubeadm, images, CNI manifests...)
resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.cluster.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "Allow all egress"
}
