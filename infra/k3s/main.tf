# Single-node k3s cluster that runs the calc application (namespace "calc").
# The API server (6443) is not exposed: the deploy pipeline talks to the node
# through SSM Run Command, and admins use SSM Session Manager.

data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_ecr_repository" "calc" {
  name = "calc"
}

resource "aws_security_group" "k3s" {
  name        = "calc-k3s"
  description = "calc on k3s: HTTP in. No SSH or Kubernetes API; use SSM."
  vpc_id      = var.vpc_id

  tags = { Name = "calc-k3s" }
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.k3s.id
  description       = "HTTP from anywhere (calc Service, k3s ServiceLB)"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.k3s.id
  description       = "Outbound for k3s install, ECR, SSM and updates"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# --- Node role: SSM + pull from ECR calc -----------------------------------
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "node" {
  name               = "calc-k3s-node"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "node_ssm" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

data "aws_iam_policy_document" "node_ecr" {
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }
  statement {
    sid = "EcrPullCalc"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
    ]
    resources = [data.aws_ecr_repository.calc.arn]
  }
}

resource "aws_iam_role_policy" "node_ecr" {
  name   = "ecr-pull-calc"
  role   = aws_iam_role.node.name
  policy = data.aws_iam_policy_document.node_ecr.json
}

resource "aws_iam_instance_profile" "node" {
  name = "calc-k3s-node"
  role = aws_iam_role.node.name
}

# --- The k3s node ----------------------------------------------------------
resource "aws_instance" "k3s" {
  ami                    = data.aws_ssm_parameter.al2023_ami.value
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.k3s.id]
  iam_instance_profile   = aws_iam_instance_profile.node.name
  monitoring             = false

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size
    encrypted             = true
    delete_on_termination = true
  }

  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    k3s_version = var.k3s_version
    region      = var.region
    registry    = split("/", data.aws_ecr_repository.calc.repository_url)[0]
  })
  user_data_replace_on_change = true

  lifecycle {
    ignore_changes = [ami]
  }

  tags = {
    Name = "calc-k3s"
    # Prometheus monitoring (zacknaviteq/opentelemetry-demo monitoring/):
    # SSM installs node_exporter on :9100 (reachable from the monitoring SG only)
    # and Prometheus discovers the instance by this tag.
    Monitoring = "node-exporter"
    Team       = "calc"
  }
}

resource "aws_eip" "k3s" {
  domain   = "vpc"
  instance = aws_instance.k3s.id
  tags     = { Name = "calc-k3s" }
}
