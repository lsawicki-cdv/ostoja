# The warnings by e-mail: alarms on the values of host/watch.py, the group's starts and removals, and a budget.
data "aws_caller_identity" "current" {}

resource "aws_sns_topic" "warnings" {
  name = "ostoja-warnings"
}

resource "aws_sns_topic_policy" "warnings" {
  arn = aws_sns_topic.warnings.arn
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = ["cloudwatch.amazonaws.com", "autoscaling.amazonaws.com"] }
        Action    = "sns:Publish"
        Resource  = aws_sns_topic.warnings.arn
        Condition = { StringEquals = { "aws:SourceAccount" = data.aws_caller_identity.current.account_id } }
      },
    ]
  })
}

# Sends nothing until the owner clicks the link in AWS's e-mail.
resource "aws_sns_topic_subscription" "owner" {
  topic_arn = aws_sns_topic.warnings.arn
  protocol  = "email"
  endpoint  = var.owner_email
}

locals {
  # Only "problems" takes no value as bad, so a lost server raises one alarm. The others wait for a value: with
  # "notBreaching" a lost server would send an all-clear.
  alarms = {
    problems = {
      metric     = "Problems"
      comparison = "GreaterThanThreshold"
      threshold  = 0
      periods    = 3
      missing    = "breaching"
    }
    disk = {
      metric     = "DiskUsedPercent"
      comparison = "GreaterThanThreshold"
      threshold  = 80
      periods    = 1
      missing    = "missing"
    }
    certificate = {
      metric     = "CertificateDaysLeft"
      comparison = "LessThanThreshold"
      threshold  = 14
      # One failed reading, as during a restart, reads 0 and is not the certificate's end.
      periods = 3
      missing = "missing"
    }
    snapshot = {
      metric     = "SnapshotAgeHours"
      comparison = "GreaterThanThreshold"
      threshold  = 30
      periods    = 1
      missing    = "missing"
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "watch" {
  # A closed server has no certificate.
  for_each = { for name, alarm in local.alarms : name => alarm if name != "certificate" || var.public }

  alarm_name          = "ostoja-${each.key}"
  namespace           = "Ostoja"
  metric_name         = each.value.metric
  statistic           = "Maximum"
  comparison_operator = each.value.comparison
  threshold           = each.value.threshold
  period              = 300
  evaluation_periods  = each.value.periods
  treat_missing_data  = each.value.missing
  alarm_actions       = [aws_sns_topic.warnings.arn]
  ok_actions          = [aws_sns_topic.warnings.arn]
}

resource "aws_autoscaling_notification" "server" {
  group_names   = [aws_autoscaling_group.server.name]
  notifications = ["autoscaling:EC2_INSTANCE_LAUNCH", "autoscaling:EC2_INSTANCE_TERMINATE"]
  topic_arn     = aws_sns_topic.warnings.arn

  # AWS sends a test message when this is created.
  depends_on = [aws_sns_topic_policy.warnings]
}

# Counts only once the Project cost label is on. It writes to the address itself, not through the topic.
resource "aws_budgets_budget" "month" {
  name         = "ostoja"
  budget_type  = "COST"
  limit_amount = "30"
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  # With credits counted, the cost would show as about 0 until they run out.
  cost_types {
    include_credit = false
  }

  cost_filter {
    name   = "TagKeyValue"
    values = ["user:Project$ostoja"]
  }

  dynamic "notification" {
    for_each = toset(["ACTUAL", "FORECASTED"])
    content {
      notification_type          = notification.value
      comparison_operator        = "GREATER_THAN"
      threshold                  = 100
      threshold_type             = "PERCENTAGE"
      subscriber_email_addresses = [var.owner_email]
    }
  }
}

# AWS knows the label only a day after the first resource carries it.
resource "aws_ce_cost_allocation_tag" "project" {
  count = var.cost_label ? 1 : 0

  tag_key = "Project"
  status  = "Active"
}
