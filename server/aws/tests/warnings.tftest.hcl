mock_provider "aws" {
  override_during = plan

  # Not a number: the source check refuses account numbers.
  mock_data "aws_caller_identity" {
    defaults = { account_id = "account-mock" }
  }
  mock_resource "aws_sns_topic" {
    defaults = { arn = "arn:aws:sns:eu-west-1::mock-topic" }
  }
}

# Every input is set, so a real terraform.tfvars does not reach the tests. Not the values of the other tests, so a
# value written into the code fails.
variables {
  domain            = "supla2.example.org"
  owner_email       = "owner2@example.org"
  first_commit      = "0123456789abcdef0123456789abcdef01234567"
  public            = false
  running           = true
  spot              = false
  cost_label        = false
  data_snapshot_id  = null
  region            = "eu-west-1"
  availability_zone = "eu-west-1b"
}

run "closed" {
  command = plan

  assert {
    condition     = sort(keys(aws_cloudwatch_metric_alarm.watch)) == tolist(["disk", "problems", "snapshot"])
    error_message = "A closed server has no certificate alarm."
  }

  assert {
    condition     = length(aws_ce_cost_allocation_tag.project) == 0
    error_message = "The cost label must not exist before cost_label is true."
  }
}

run "open" {
  command = plan

  variables {
    public = true
  }

  assert {
    condition = jsonencode({ for name, a in aws_cloudwatch_metric_alarm.watch : name => [
      a.metric_name, a.comparison_operator, a.threshold, a.period, a.evaluation_periods, a.treat_missing_data
      ] }) == jsonencode({
      certificate = ["CertificateDaysLeft", "LessThanThreshold", 14, 300, 3, "missing"]
      disk        = ["DiskUsedPercent", "GreaterThanThreshold", 80, 300, 1, "missing"]
      problems    = ["Problems", "GreaterThanThreshold", 0, 300, 3, "breaching"]
      snapshot    = ["SnapshotAgeHours", "GreaterThanThreshold", 30, 300, 1, "missing"]
    })
    error_message = "The limits and times must be those of the design, and only the first alarm takes no value as bad."
  }

  assert {
    condition = alltrue([for a in aws_cloudwatch_metric_alarm.watch :
      a.namespace == "Ostoja" && a.statistic == "Maximum" && a.dimensions == null && a.datapoints_to_alarm == null
    && a.actions_enabled != false])
    error_message = "Every alarm watches one value without dimensions."
  }

  assert {
    condition = alltrue([for a in aws_cloudwatch_metric_alarm.watch :
      a.alarm_actions == toset([aws_sns_topic.warnings.arn]) && a.ok_actions == toset([aws_sns_topic.warnings.arn])
    && a.insufficient_data_actions == null])
    error_message = "Every alarm must tell the topic of the start and of the end."
  }
}

run "topic" {
  command = plan

  assert {
    condition = (aws_sns_topic_subscription.owner.topic_arn == aws_sns_topic.warnings.arn
      && aws_sns_topic_subscription.owner.protocol == "email"
    && aws_sns_topic_subscription.owner.endpoint == "owner2@example.org")
    error_message = "The topic must send to the owner's address."
  }

  assert {
    condition = (aws_sns_topic_policy.warnings.arn == aws_sns_topic.warnings.arn
      && jsonencode(jsondecode(aws_sns_topic_policy.warnings.policy).Statement) == jsonencode([
        {
          Effect    = "Allow"
          Principal = { Service = ["cloudwatch.amazonaws.com", "autoscaling.amazonaws.com"] }
          Action    = "sns:Publish"
          Resource  = "arn:aws:sns:eu-west-1::mock-topic"
          Condition = { StringEquals = { "aws:SourceAccount" = "account-mock" } }
        },
    ]))
    error_message = "Only CloudWatch and Auto Scaling of this account may publish."
  }

  assert {
    condition = (aws_autoscaling_notification.server.topic_arn == aws_sns_topic.warnings.arn
      && aws_autoscaling_notification.server.group_names == toset([aws_autoscaling_group.server.name])
      && aws_autoscaling_notification.server.notifications == toset([
        "autoscaling:EC2_INSTANCE_LAUNCH", "autoscaling:EC2_INSTANCE_TERMINATE",
    ]))
    error_message = "The group must report its starts and removals."
  }
}

run "money" {
  command = plan

  assert {
    condition = (aws_budgets_budget.month.budget_type == "COST" && aws_budgets_budget.month.time_unit == "MONTHLY"
    && aws_budgets_budget.month.limit_amount == "30" && aws_budgets_budget.month.limit_unit == "USD")
    error_message = "The budget must be $30 a month."
  }

  assert {
    condition = jsonencode([for f in aws_budgets_budget.month.cost_filter : [f.name, f.values]]) == jsonencode([
      ["TagKeyValue", ["user:Project$ostoja"]],
    ])
    error_message = "The budget must count what is labelled Project = ostoja."
  }

  assert {
    condition = jsonencode(sort([for n in aws_budgets_budget.month.notification : n.notification_type])) == jsonencode(
    ["ACTUAL", "FORECASTED"])
    error_message = "The budget must warn on the actual and the forecast cost."
  }

  # Credits would hide the cost until they run out. The others, when not set, take the provider's defaults.
  assert {
    condition = alltrue([for c in aws_budgets_budget.month.cost_types :
      c.include_credit == false
      && alltrue([for v in [c.include_discount, c.include_other_subscription, c.include_recurring, c.include_refund,
      c.include_subscription, c.include_support, c.include_tax, c.include_upfront] : v != false])
    && c.use_amortized != true && c.use_blended != true]) && length(aws_budgets_budget.month.cost_types) == 1
    error_message = "The budget must count the cost before credits, and everything else as usual."
  }

  # Straight to the address, so budgets need no right to publish to the topic.
  assert {
    condition = alltrue([for n in aws_budgets_budget.month.notification :
      n.comparison_operator == "GREATER_THAN" && n.threshold == 100 && n.threshold_type == "PERCENTAGE"
      && n.subscriber_email_addresses == toset(["owner2@example.org"])
    && length(coalesce(n.subscriber_sns_topic_arns, [])) == 0])
    error_message = "Both warnings must go to the owner's address when the $30 are passed."
  }
}

run "cost_label" {
  command = plan

  variables {
    cost_label = true
  }

  assert {
    condition = (length(aws_ce_cost_allocation_tag.project) == 1
      && aws_ce_cost_allocation_tag.project[0].tag_key == "Project"
    && aws_ce_cost_allocation_tag.project[0].status == "Active")
    error_message = "The Project cost label must be switched on."
  }
}
