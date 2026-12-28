terraform {
  required_version = ">= 1.6"
  required_providers {
    aws   = { source = "hashicorp/aws", version = "~> 6.0" }
    local = { source = "hashicorp/local", version = "~> 2.5" }
  }
}

provider "aws" {
  region = var.region
  # Refuse to run against any other AWS account.
  allowed_account_ids = [var.account_id]
  default_tags { tags = { Project = "eventhub-devops", ManagedBy = "terraform" } }
}

locals {
  name = "eventhub"
  servers = {
    app        = { type = "c7i-flex.large", disk = 30 } # Docker Compose + Minikube
    ci         = { type = "m7i-flex.large", disk = 40 } # Jenkins + SonarQube (needs 8 GB)
    monitoring = { type = "t3.small", disk = 20 }       # Prometheus + Grafana + Alertmanager
  }
  public_ports = { "App on Docker Compose" = 8080, "App on Kubernetes" = 30080 }
  # Tools: only reachable from admin_cidr.
  admin_ports = { SSH = 22, SonarQube = 9000, Grafana = 3000, Prometheus = 9090, Alertmanager = 9093, Jenkins = 8081 }
}

# ---------- Network
resource "aws_vpc" "main" {
  cidr_block           = "10.44.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = local.name }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = local.name }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.44.1.0/24"
  availability_zone       = "${var.region}a"
  map_public_ip_on_launch = true
  tags                    = { Name = "${local.name}-public" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  tags = { Name = "${local.name}-public" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "servers" {
  name        = "${local.name}-servers"
  description = "EventHub servers"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${local.name}-servers" }
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.servers.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "internal" {
  security_group_id            = aws_security_group.servers.id
  description                  = "Traffic between the servers"
  ip_protocol                  = "-1"
  referenced_security_group_id = aws_security_group.servers.id
}

resource "aws_vpc_security_group_ingress_rule" "public" {
  for_each          = local.public_ports
  security_group_id = aws_security_group.servers.id
  description       = each.key
  ip_protocol       = "tcp"
  from_port         = each.value
  to_port           = each.value
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "admin" {
  for_each          = local.admin_ports
  security_group_id = aws_security_group.servers.id
  description       = each.key
  ip_protocol       = "tcp"
  from_port         = each.value
  to_port           = each.value
  cidr_ipv4         = var.admin_cidr
}

# ---------- Image registry
resource "aws_ecr_repository" "images" {
  for_each     = toset(["eventhub-backend", "eventhub-frontend"])
  name         = each.key
  force_delete = true # so "terraform destroy" also removes the pushed images
}

resource "aws_ecr_lifecycle_policy" "images" {
  for_each   = aws_ecr_repository.images
  repository = each.value.name
  policy = jsonencode({ rules = [{
    rulePriority = 1
    description  = "Keep the newest 30 image entries"
    selection    = { tagStatus = "any", countType = "imageCountMoreThan", countNumber = 30 }
    action       = { type = "expire" }
  }] })
}

# ---------- Server permissions: CI pushes images, the app server only pulls them.
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "server" {
  for_each           = { ci = "PowerUser", app = "ReadOnly" }
  name               = "${local.name}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "ecr" {
  for_each   = { ci = "PowerUser", app = "ReadOnly" }
  role       = aws_iam_role.server[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistry${each.value}"
}

resource "aws_iam_instance_profile" "server" {
  for_each = aws_iam_role.server
  name     = each.value.name
  role     = each.value.name
}

# ---------- Servers
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_key_pair" "deployer" {
  key_name   = "${local.name}-deployer"
  public_key = file(var.public_key_path)
}

resource "aws_instance" "server" {
  for_each      = local.servers
  ami           = data.aws_ami.ubuntu.id
  instance_type = each.value.type
  subnet_id     = aws_subnet.public.id
  # Needed to reach the website; the security group only opens the app ports to everyone.
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.servers.id]
  key_name                    = aws_key_pair.deployer.key_name
  iam_instance_profile        = try(aws_iam_instance_profile.server[each.key].name, null)
  tags                        = { Name = "${local.name}-${each.key}" }

  root_block_device {
    volume_size = each.value.disk
    volume_type = "gp3"
    encrypted   = true
  }
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2 # lets the Jenkins container use the CI server's role
  }
  lifecycle { ignore_changes = [ami] } # a newer Ubuntu image must not replace the servers
}

# Ansible reads the server addresses from here.
resource "local_file" "inventory" {
  filename        = "${path.module}/../ansible/inventory.ini"
  file_permission = "0644"
  content = join("\n", concat(
    [for name, s in aws_instance.server : "${name} ansible_host=${s.public_ip} private_ip=${s.private_ip}"],
    ["", "[all:vars]", "ansible_user=ubuntu", "aws_region=${var.region}",
    "ecr_registry=${split("/", aws_ecr_repository.images["eventhub-backend"].repository_url)[0]}", ""]
  ))
}
