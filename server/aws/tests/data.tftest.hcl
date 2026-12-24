mock_provider "aws" {
  override_during = plan

  # Only resources named here have known ids in a plan.
  mock_resource "aws_iam_role" {
    defaults = {
      id  = "role-mock"
      arn = "arn:aws:iam:::role/mock"
    }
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
  data_snapshot_id  = "snap-mock-one"
  region            = "eu-north-1"
  availability_zone = "eu-north-1b"
}

run "disk" {
  command = plan

  assert {
    condition = (aws_ebs_volume.data.size == 10 && aws_ebs_volume.data.type == "gp3"
    && aws_ebs_volume.data.encrypted)
    error_message = "The data disk must be 10 GB of gp3, encrypted."
  }

  assert {
    condition     = aws_ebs_volume.data.availability_zone == "eu-north-1b"
    error_message = "The data disk must be in the subnet's zone."
  }

  assert {
    condition     = aws_ebs_volume.data.tags["Backup"] == "ostoja"
    error_message = "The data disk must have the backup label."
  }

  assert {
    condition     = aws_ebs_volume.data.snapshot_id == "snap-mock-one"
    error_message = "data_snapshot_id must reach the disk."
  }
}

run "disk_from_other_inputs" {
  command = plan

  variables {
    data_snapshot_id  = "snap-mock-two"
    availability_zone = "eu-north-1c"
  }

  assert {
    condition = (aws_ebs_volume.data.snapshot_id == "snap-mock-two"
    && aws_ebs_volume.data.availability_zone == "eu-north-1c")
    error_message = "The snapshot and the zone must come from the inputs."
  }
}

run "backup" {
  command = plan

  assert {
    condition = (aws_dlm_lifecycle_policy.backup.state == "ENABLED"
    && aws_dlm_lifecycle_policy.backup.execution_role_arn == aws_iam_role.backup.arn)
    error_message = "The policy must be on and use its own role."
  }

  assert {
    condition = (toset(aws_dlm_lifecycle_policy.backup.policy_details[0].resource_types) == toset(["VOLUME"])
    && aws_dlm_lifecycle_policy.backup.policy_details[0].target_tags == tomap({ Backup = "ostoja" }))
    error_message = "The policy must take the disks with the backup label, and nothing else."
  }

  assert {
    condition = (length(aws_dlm_lifecycle_policy.backup.policy_details[0].schedule) == 1
      && aws_dlm_lifecycle_policy.backup.policy_details[0].schedule[0].create_rule[0].interval == 24
    && aws_dlm_lifecycle_policy.backup.policy_details[0].schedule[0].create_rule[0].interval_unit == "HOURS")
    error_message = "The policy must take one snapshot a day."
  }

  assert {
    condition = (aws_dlm_lifecycle_policy.backup.policy_details[0].schedule[0].retain_rule[0].interval == 30
    && aws_dlm_lifecycle_policy.backup.policy_details[0].schedule[0].retain_rule[0].interval_unit == "DAYS")
    error_message = "A snapshot must be kept 30 days."
  }

  assert {
    condition     = aws_dlm_lifecycle_policy.backup.policy_details[0].schedule[0].copy_tags
    error_message = "The snapshots must get the disk's labels."
  }
}

run "backup_role" {
  command = plan

  assert {
    condition = jsonencode(jsondecode(aws_iam_role.backup.assume_role_policy).Statement) == jsonencode([
      { Effect = "Allow", Principal = { Service = "dlm.amazonaws.com" }, Action = "sts:AssumeRole" },
    ])
    error_message = "Only the lifecycle service may use the role."
  }

  assert {
    condition     = aws_iam_role_policy.backup.role == aws_iam_role.backup.id
    error_message = "The rights must be on the policy's role."
  }

  assert {
    condition = jsonencode(jsondecode(aws_iam_role_policy.backup.policy).Statement) == jsonencode([
      {
        Effect   = "Allow"
        Action   = ["ec2:DescribeVolumes", "ec2:DescribeSnapshots"]
        Resource = "*"
      },
      {
        Effect    = "Allow"
        Action    = "ec2:CreateSnapshot"
        Resource  = "arn:aws:ec2:*:*:volume/*"
        Condition = { StringEquals = { "ec2:ResourceTag/Backup" = "ostoja" } }
      },
      {
        Effect   = "Allow"
        Action   = ["ec2:CreateSnapshot", "ec2:CreateTags"]
        Resource = "arn:aws:ec2:*::snapshot/*"
      },
      {
        Effect    = "Allow"
        Action    = "ec2:DeleteSnapshot"
        Resource  = "arn:aws:ec2:*::snapshot/*"
        Condition = { StringEquals = { "ec2:ResourceTag/Backup" = "ostoja" } }
      },
    ])
    error_message = "The role may only snapshot labelled disks, label snapshots and delete labelled ones."
  }
}
