locals {
  arch = var.spot ? "amd64" : "arm64"

  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    setup   = file("${path.module}/host/setup.sh")
    claim   = file("${path.module}/host/claim.py")
    service = file("${path.module}/host/ostoja-setup.service")
    settings = {
      REGION         = var.region
      DATA_VOLUME_ID = aws_ebs_volume.data.id
      ADDRESS_ID     = aws_eip.server.allocation_id
      MAIL_PARAMETER = aws_ssm_parameter.mail.name
      DOMAIN         = var.domain
      FIRST_COMMIT   = var.first_commit
    }
  })
}

# Canonical's public parameter with the newest Ubuntu 24.04 image.
data "aws_ssm_parameter" "image" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/${local.arch}/hvm/ebs-gp3/ami-id"
}

resource "aws_launch_template" "server" {
  name          = "ostoja-server"
  image_id      = data.aws_ssm_parameter.image.insecure_value
  instance_type = var.spot ? "t3.small" : "t4g.small"
  user_data     = base64gzip(local.user_data)

  vpc_security_group_ids = [aws_security_group.server.id]

  iam_instance_profile {
    name = aws_iam_instance_profile.server.name
  }

  # Without a maximum price, which would make interruptions more frequent.
  dynamic "instance_market_options" {
    for_each = var.spot ? [true] : []
    content {
      market_type = "spot"
    }
  }

  # Load cannot add cost.
  credit_specification {
    cpu_credits = "standard"
  }

  block_device_mappings {
    device_name = "/dev/sda1"
    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  # One hop: the host reaches the metadata service, containers do not.
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  # default_tags does not reach what the group makes. The server's rights depend on these labels.
  dynamic "tag_specifications" {
    for_each = toset(["instance", "volume", "network-interface"])
    content {
      resource_type = tag_specifications.value
      tags          = { Project = "ostoja" }
    }
  }
}

# Exactly one server, or none. It is replaced by hand after a change: there is no instance refresh.
resource "aws_autoscaling_group" "server" {
  name                = "ostoja-server"
  min_size            = var.running ? 1 : 0
  max_size            = var.running ? 1 : 0
  desired_capacity    = var.running ? 1 : 0
  vpc_zone_identifier = [aws_subnet.public.id]
  health_check_type   = "EC2"
  # Setup is slow, and whether the stack is healthy is the alarms' concern.
  wait_for_capacity_timeout = "0"

  launch_template {
    id      = aws_launch_template.server.id
    version = "$Latest"
  }

  # The old server goes first: the data disk can be attached to one only.
  instance_maintenance_policy {
    min_healthy_percentage = 0
    max_healthy_percentage = 100
  }

  # A server that starts without its rights waits long before Session Manager tries again.
  depends_on = [aws_iam_role_policy.server]
}
