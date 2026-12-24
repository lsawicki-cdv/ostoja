mock_provider "aws" {
  override_during = plan

  mock_resource "aws_iam_role" {
    defaults = {
      id  = "role-mock"
      arn = "arn:aws:iam:::role/mock"
    }
  }
  mock_resource "aws_ebs_volume" {
    defaults = { arn = "arn:aws:ec2:mock:volume" }
  }
  mock_resource "aws_eip" {
    defaults = { arn = "arn:aws:ec2:mock:address" }
  }
  mock_resource "aws_ssm_parameter" {
    defaults = { arn = "arn:aws:ssm:mock:parameter" }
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
  region            = "eu-west-1"
  availability_zone = "eu-west-1b"
}

run "who_uses_the_role" {
  command = plan

  assert {
    condition = jsonencode(jsondecode(aws_iam_role.server.assume_role_policy).Statement) == jsonencode([
      { Effect = "Allow", Principal = { Service = "ec2.amazonaws.com" }, Action = "sts:AssumeRole" },
    ])
    error_message = "Only an EC2 server may use the role."
  }

  assert {
    condition = (aws_iam_role_policy.server.role == aws_iam_role.server.id
    && aws_iam_instance_profile.server.role == aws_iam_role.server.name)
    error_message = "The rights and the server's profile must belong to the server's role."
  }
}

# The whole list, so there is no detach, no delete and no "*" action.
run "rights" {
  command = plan

  assert {
    condition = jsonencode(jsondecode(aws_iam_role_policy.server.policy).Statement) == jsonencode([
      {
        Effect = "Allow"
        Action = [
          "ssm:UpdateInstanceInformation",
          "ssmmessages:CreateControlChannel",
          "ssmmessages:CreateDataChannel",
          "ssmmessages:OpenControlChannel",
          "ssmmessages:OpenDataChannel",
        ]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = "ssm:GetParameter"
        Resource = "arn:aws:ssm:mock:parameter"
      },
      {
        Effect    = "Allow"
        Action    = "cloudwatch:PutMetricData"
        Resource  = "*"
        Condition = { StringEquals = { "cloudwatch:namespace" = "Ostoja" } }
      },
      {
        Effect   = "Allow"
        Action   = ["ec2:DescribeVolumes", "ec2:DescribeSnapshots", "ec2:DescribeAddresses"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = "ec2:AttachVolume"
        Resource = "arn:aws:ec2:mock:volume"
      },
      {
        Effect   = "Allow"
        Action   = "ec2:AssociateAddress"
        Resource = "arn:aws:ec2:mock:address"
      },
      {
        Effect    = "Allow"
        Action    = ["ec2:AttachVolume", "ec2:AssociateAddress"]
        Resource  = "arn:aws:ec2:eu-west-1:*:instance/*"
        Condition = { StringEquals = { "ec2:ResourceTag/Project" = "ostoja" } }
      },
      {
        Effect    = "Allow"
        Action    = "ec2:AssociateAddress"
        Resource  = "arn:aws:ec2:eu-west-1:*:network-interface/*"
        Condition = { StringEquals = { "ec2:ResourceTag/Project" = "ostoja" } }
      },
    ])
    error_message = "The server's rights must be exactly those of the design."
  }
}
