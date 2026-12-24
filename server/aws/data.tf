# All of the server's data; the server itself can be replaced.
resource "aws_ebs_volume" "data" {
  availability_zone = aws_subnet.public.availability_zone
  size              = 10
  type              = "gp3"
  encrypted         = true
  snapshot_id       = var.data_snapshot_id

  # The nightly policy takes the disks with this label.
  tags = {
    Backup = "ostoja"
  }

  lifecycle {
    prevent_destroy = true
    # A snapshot counts only when the disk is created.
    ignore_changes = [snapshot_id]
  }
}

resource "aws_iam_role" "backup" {
  name = "ostoja-backup"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Principal = { Service = "dlm.amazonaws.com" }, Action = "sts:AssumeRole" },
    ]
  })
}

# Narrower than AWS's ready-made policy. Snapshots taken by hand have no label and cannot be deleted with this.
resource "aws_iam_role_policy" "backup" {
  name = "ostoja-backup"
  role = aws_iam_role.backup.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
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
    ]
  })
}

resource "aws_dlm_lifecycle_policy" "backup" {
  description        = "Nightly snapshot of the data disk"
  execution_role_arn = aws_iam_role.backup.arn
  state              = "ENABLED"

  policy_details {
    resource_types = ["VOLUME"]
    target_tags = {
      Backup = "ostoja"
    }

    schedule {
      name      = "nightly"
      copy_tags = true

      create_rule {
        interval      = 24
        interval_unit = "HOURS"
        times         = ["01:00"]
      }

      retain_rule {
        interval      = 30
        interval_unit = "DAYS"
      }
    }
  }
}
