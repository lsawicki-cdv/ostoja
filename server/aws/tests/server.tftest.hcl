mock_provider "aws" {
  override_during = plan

  mock_data "aws_ssm_parameter" {
    defaults = { insecure_value = "ami-mock" }
  }
  mock_resource "aws_iam_role" {
    defaults = {
      id  = "role-mock"
      arn = "arn:aws:iam:::role/mock"
    }
  }
  mock_resource "aws_subnet" {
    defaults = { id = "subnet-mock" }
  }
  mock_resource "aws_security_group" {
    defaults = { id = "sg-mock" }
  }
  mock_resource "aws_launch_template" {
    defaults = { id = "lt-mock" }
  }
  mock_resource "aws_ebs_volume" {
    defaults = { id = "vol-0123456789abcdef0" }
  }
  mock_resource "aws_eip" {
    defaults = { allocation_id = "eipalloc-mock" }
  }
}

# Every input is set, so a real terraform.tfvars does not reach the tests.
variables {
  domain            = "supla.example.org"
  owner_email       = "owner@example.org"
  first_commit      = "0123456789abcdef0123456789abcdef01234567"
  public            = false
  running           = true
  spot              = false
  cost_label        = false
  data_snapshot_id  = null
  region            = "eu-north-1"
  availability_zone = "eu-north-1b"
}

run "template" {
  command = plan

  assert {
    condition     = aws_launch_template.server.instance_type == "t4g.small"
    error_message = "The server must be a t4g.small."
  }

  assert {
    condition = (data.aws_ssm_parameter.image.name == "/aws/service/canonical/ubuntu/server/24.04/stable/current/arm64/hvm/ebs-gp3/ami-id"
    && aws_launch_template.server.image_id == "ami-mock")
    error_message = "The image must be Canonical's Ubuntu 24.04 for arm64."
  }

  assert {
    condition     = length(aws_launch_template.server.instance_market_options) == 0
    error_message = "The server must not be a spot server."
  }

  assert {
    condition     = aws_launch_template.server.credit_specification[0].cpu_credits == "standard"
    error_message = "CPU credits must be standard."
  }

  assert {
    condition = (length(aws_launch_template.server.block_device_mappings) == 1
      && aws_launch_template.server.block_device_mappings[0].device_name == "/dev/sda1"
      && aws_launch_template.server.block_device_mappings[0].ebs[0].volume_size == 20
      && aws_launch_template.server.block_device_mappings[0].ebs[0].volume_type == "gp3"
      && aws_launch_template.server.block_device_mappings[0].ebs[0].encrypted == "true"
    && aws_launch_template.server.block_device_mappings[0].ebs[0].delete_on_termination == "true")
    error_message = "The system disk must be 20 GB, encrypted, and go with the server."
  }

  assert {
    condition = (aws_launch_template.server.metadata_options[0].http_endpoint == "enabled"
      && aws_launch_template.server.metadata_options[0].http_tokens == "required"
    && aws_launch_template.server.metadata_options[0].http_put_response_hop_limit == 1)
    error_message = "The metadata service must require tokens and answer the host only."
  }

  assert {
    condition     = aws_launch_template.server.key_name == null
    error_message = "The server must have no key pair."
  }

  assert {
    condition = (aws_launch_template.server.vpc_security_group_ids == toset(["sg-mock"])
      && length(aws_launch_template.server.network_interfaces) == 0
    && aws_launch_template.server.iam_instance_profile[0].name == aws_iam_instance_profile.server.name)
    error_message = "The server must have the firewall and the server role."
  }

  assert {
    condition = jsonencode({ for s in aws_launch_template.server.tag_specifications : s.resource_type => s.tags }) == jsonencode({
      instance          = { Project = "ostoja" }
      network-interface = { Project = "ostoja" }
      volume            = { Project = "ostoja" }
    })
    error_message = "The server, its disk and its network interface must be labelled."
  }
}

run "spot" {
  command = plan

  variables {
    spot = true
  }

  assert {
    condition     = aws_launch_template.server.instance_type == "t3.small"
    error_message = "A spot server must be a t3.small."
  }

  assert {
    condition     = data.aws_ssm_parameter.image.name == "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
    error_message = "A spot server needs the amd64 image."
  }

  assert {
    condition = (aws_launch_template.server.instance_market_options[0].market_type == "spot"
    && length(aws_launch_template.server.instance_market_options[0].spot_options) == 0)
    error_message = "A spot server has no maximum price."
  }

  assert {
    condition = (aws_launch_template.server.credit_specification[0].cpu_credits == "standard"
      && aws_launch_template.server.block_device_mappings[0].ebs[0].encrypted == "true"
      && aws_launch_template.server.metadata_options[0].http_tokens == "required"
      && aws_launch_template.server.metadata_options[0].http_put_response_hop_limit == 1
      && aws_launch_template.server.key_name == null
    && length(aws_launch_template.server.tag_specifications) == 3)
    error_message = "A spot server keeps the other settings."
  }
}

run "group" {
  command = plan

  assert {
    condition = (aws_autoscaling_group.server.min_size == 1 && aws_autoscaling_group.server.max_size == 1
    && aws_autoscaling_group.server.desired_capacity == 1)
    error_message = "The group must hold one server."
  }

  assert {
    condition     = aws_autoscaling_group.server.vpc_zone_identifier == toset(["subnet-mock"])
    error_message = "The server must be in the data disk's subnet."
  }

  assert {
    condition     = aws_autoscaling_group.server.health_check_type == "EC2"
    error_message = "The group must use EC2's checks."
  }

  assert {
    condition = (aws_autoscaling_group.server.instance_maintenance_policy[0].min_healthy_percentage == 0
    && aws_autoscaling_group.server.instance_maintenance_policy[0].max_healthy_percentage == 100)
    error_message = "The old server must go before a new one starts."
  }

  assert {
    condition     = length(aws_autoscaling_group.server.instance_refresh) == 0
    error_message = "A change must not replace the server by itself."
  }

  assert {
    condition = (aws_autoscaling_group.server.launch_template[0].id == "lt-mock"
    && aws_autoscaling_group.server.launch_template[0].version == "$Latest")
    error_message = "The group must use the newest version of the template."
  }

  assert {
    condition     = aws_autoscaling_group.server.wait_for_capacity_timeout == "0"
    error_message = "apply must not wait for the server."
  }
}

run "no_server" {
  command = plan

  variables {
    running = false
  }

  assert {
    condition = (aws_autoscaling_group.server.min_size == 0 && aws_autoscaling_group.server.max_size == 0
    && aws_autoscaling_group.server.desired_capacity == 0)
    error_message = "With running = false there must be no server."
  }
}

run "user_data" {
  command = plan

  assert {
    condition     = aws_launch_template.server.user_data == base64gzip(local.user_data)
    error_message = "The template must carry the user data, compressed."
  }

  # AWS takes 16 KB before base64, which has 4 characters for 3 bytes. 4 KB are left for growth.
  assert {
    condition     = length(aws_launch_template.server.user_data) * 3 / 4 <= 12288
    error_message = "The compressed user data must stay under 12 KB."
  }

  assert {
    condition = (startswith(local.user_data, "#cloud-config\n")
    && toset(keys(yamldecode(local.user_data))) == toset(["write_files", "runcmd"]))
    error_message = "The user data must be a cloud-config that writes files and runs commands."
  }

  # The whole list, so nothing else, and no secret, is placed on the server.
  assert {
    condition = jsonencode([for f in yamldecode(local.user_data).write_files : [f.path, f.permissions]]) == jsonencode([
      ["/usr/local/lib/ostoja/setup.sh", "0755"],
      ["/usr/local/lib/ostoja/claim.py", "0644"],
      ["/etc/systemd/system/ostoja-setup.service", "0644"],
      ["/etc/ostoja/server.env", "0644"],
    ])
    error_message = "The user data must place setup.sh, claim.py, the service and the settings."
  }

  assert {
    condition = (yamldecode(local.user_data).write_files[0].content == file("host/setup.sh")
      && yamldecode(local.user_data).write_files[1].content == file("host/claim.py")
    && yamldecode(local.user_data).write_files[2].content == file("host/ostoja-setup.service"))
    error_message = "The programs and the service must be the repository's, unchanged."
  }

  assert {
    condition = yamldecode(local.user_data).write_files[3].content == join("", [
      "REGION=eu-north-1\n",
      "DATA_VOLUME_ID=vol-0123456789abcdef0\n",
      "ADDRESS_ID=eipalloc-mock\n",
      "MAIL_PARAMETER=/ostoja/mail\n",
      "DOMAIN=supla.example.org\n",
      "FIRST_COMMIT=0123456789abcdef0123456789abcdef01234567\n",
    ])
    error_message = "The settings must be exactly the six of the plan, without quotes."
  }

  assert {
    condition = alltrue([
      for line in split("\n", trimsuffix(yamldecode(local.user_data).write_files[3].content, "\n")) : (
        strcontains(file("host/setup.sh"), "        ${split("=", line)[0]}) ")
        || strcontains(file("host/claim.py"), "values['${split("=", line)[0]}']")
      )
    ])
    error_message = "setup.sh or claim.py must read every setting."
  }

  # The service repeats until it succeeds, so cloud-init must not wait for it.
  assert {
    condition = jsonencode(yamldecode(local.user_data).runcmd) == jsonencode([
      ["systemctl", "enable", "ostoja-setup.service"],
      ["systemctl", "start", "--no-block", "ostoja-setup.service"],
    ])
    error_message = "The service must be enabled and started without waiting."
  }
}

run "user_data_from_other_inputs" {
  command = plan

  variables {
    domain            = "supla2.example.org"
    first_commit      = "89abcdef0123456789abcdef0123456789abcdef"
    region            = "eu-west-1"
    availability_zone = "eu-west-1b"
  }

  assert {
    condition = (strcontains(yamldecode(local.user_data).write_files[3].content, "REGION=eu-west-1\n")
      && strcontains(yamldecode(local.user_data).write_files[3].content, "DOMAIN=supla2.example.org\n")
    && strcontains(yamldecode(local.user_data).write_files[3].content, "FIRST_COMMIT=89abcdef0123456789abcdef0123456789abcdef\n"))
    error_message = "The settings must come from the inputs."
  }
}
