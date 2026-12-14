locals {
  common_tags = {
    Owner       = var.owner
    Environment = var.environment
    ManagedBy   = "terraform"
  }

  instance_tags = merge(local.common_tags, {
    Name          = var.name
    "Patch Group" = var.patch_group
  })

  ami_id    = var.ami_id != null ? var.ami_id : data.aws_ami.al2023.id
  subnet_id = var.subnet_id != null ? var.subnet_id : data.aws_subnets.selected.ids[0]
}

# ---------------------------------------------------------------------------
# Network lookups (default VPC unless vpc_id is set)
# ---------------------------------------------------------------------------
data "aws_vpc" "selected" {
  id      = var.vpc_id
  default = var.vpc_id == null ? true : null
}

data "aws_subnets" "selected" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.selected.id]
  }
}

# ---------------------------------------------------------------------------
# Latest Amazon Linux 2023 AMI (used when ami_id is not set)
# ---------------------------------------------------------------------------
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# ---------------------------------------------------------------------------
# Security group: no inbound rules. Access is through SSM Session Manager.
# ---------------------------------------------------------------------------
resource "aws_security_group" "ops" {
  name_prefix = "${var.name}-"
  description = "Ops server: no inbound access, outbound allowed"
  vpc_id      = data.aws_vpc.selected.id

  egress {
    description = "Allow all outbound (package repos, SSM, CloudWatch)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle {
    create_before_destroy = true
  }
}

# ---------------------------------------------------------------------------
# IAM role: SSM Session Manager + CloudWatch agent (least privilege managed policies)
# ---------------------------------------------------------------------------
resource "aws_iam_role" "ops" {
  name_prefix = "${var.name}-"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.ops.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy_attachment" "cloudwatch" {
  role       = aws_iam_role.ops.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_instance_profile" "ops" {
  name_prefix = "${var.name}-"
  role        = aws_iam_role.ops.name
}

# ---------------------------------------------------------------------------
# Launch template: the reusable "standard ops server" definition
# ---------------------------------------------------------------------------
resource "aws_launch_template" "ops" {
  name_prefix   = "${var.name}-"
  description   = "Standard ops server (Amazon Linux 2023, encrypted gp3, IMDSv2)"
  image_id      = local.ami_id
  instance_type = var.instance_type

  user_data = var.run_bootstrap ? base64encode(file("${path.module}/user_data.sh")) : null

  iam_instance_profile {
    name = aws_iam_instance_profile.ops.name
  }

  # Require IMDSv2
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = var.root_volume_size
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  network_interfaces {
    associate_public_ip_address = var.associate_public_ip
    subnet_id                   = local.subnet_id
    security_groups             = [aws_security_group.ops.id]
    delete_on_termination       = true
  }

  tag_specifications {
    resource_type = "instance"
    tags          = local.instance_tags
  }

  tag_specifications {
    resource_type = "volume"
    tags          = merge(local.common_tags, { Name = "${var.name}-root" })
  }
}

# ---------------------------------------------------------------------------
# The ops server, launched from the template
# ---------------------------------------------------------------------------
resource "aws_instance" "ops" {
  launch_template {
    id      = aws_launch_template.ops.id
    version = aws_launch_template.ops.latest_version
  }

  tags = local.instance_tags
}
