resource "aws_iam_role" "server" {
  name = "ostoja-server"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Principal = { Service = "ec2.amazonaws.com" }, Action = "sts:AssumeRole" },
    ]
  })
}

# AWS's ready-made Session Manager policy also reads every parameter of the account, so it is not used.
resource "aws_iam_role_policy" "server" {
  name = "ostoja-server"
  role = aws_iam_role.server.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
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
        Resource = aws_ssm_parameter.mail.arn
      },
      {
        Effect    = "Allow"
        Action    = "cloudwatch:PutMetricData"
        Resource  = "*"
        Condition = { StringEquals = { "cloudwatch:namespace" = "Ostoja" } }
      },
      # AWS cannot limit a describe action to resources.
      {
        Effect   = "Allow"
        Action   = ["ec2:DescribeVolumes", "ec2:DescribeSnapshots", "ec2:DescribeAddresses"]
        Resource = "*"
      },
      # AWS checks each resource of a call, so the disk or address and the server's side are all named.
      {
        Effect   = "Allow"
        Action   = "ec2:AttachVolume"
        Resource = aws_ebs_volume.data.arn
      },
      {
        Effect   = "Allow"
        Action   = "ec2:AssociateAddress"
        Resource = aws_eip.server.arn
      },
      {
        Effect    = "Allow"
        Action    = ["ec2:AttachVolume", "ec2:AssociateAddress"]
        Resource  = "arn:aws:ec2:${var.region}:*:instance/*"
        Condition = { StringEquals = { "ec2:ResourceTag/Project" = "ostoja" } }
      },
      {
        Effect    = "Allow"
        Action    = "ec2:AssociateAddress"
        Resource  = "arn:aws:ec2:${var.region}:*:network-interface/*"
        Condition = { StringEquals = { "ec2:ResourceTag/Project" = "ostoja" } }
      },
    ]
  })
}

resource "aws_iam_instance_profile" "server" {
  name = "ostoja-server"
  role = aws_iam_role.server.name
}
