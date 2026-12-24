mock_provider "aws" {
  override_during = plan

  # Only resources named here have known ids in a plan.
  mock_resource "aws_vpc" {
    defaults = { id = "vpc-mock" }
  }
  mock_resource "aws_internet_gateway" {
    defaults = { id = "igw-mock" }
  }
  mock_resource "aws_subnet" {
    defaults = { id = "subnet-mock" }
  }
  mock_resource "aws_route_table" {
    defaults = { id = "rtb-mock" }
  }
  mock_resource "aws_security_group" {
    defaults = { id = "sg-mock" }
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

run "closed" {
  command = plan

  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.public) == 0
    error_message = "A closed server must have no incoming rule."
  }

  assert {
    condition     = length(aws_security_group.server.ingress) == 0
    error_message = "Incoming rules must not be written inside the security group."
  }

  assert {
    condition = (aws_vpc_security_group_egress_rule.all.ip_protocol == "-1"
      && aws_vpc_security_group_egress_rule.all.cidr_ipv4 == "0.0.0.0/0"
    && aws_vpc_security_group_egress_rule.all.security_group_id == aws_security_group.server.id)
    error_message = "Outgoing traffic must be open."
  }

  assert {
    condition = (aws_subnet.public.availability_zone == "eu-north-1b"
      && aws_subnet.public.map_public_ip_on_launch
    && aws_subnet.public.vpc_id == aws_vpc.main.id)
    error_message = "The subnet must be in the input zone and give temporary public addresses."
  }

  assert {
    condition = (aws_route_table_association.public.subnet_id == aws_subnet.public.id
      && aws_route_table_association.public.route_table_id == aws_route_table.public.id
    && one(aws_route_table.public.route).gateway_id == aws_internet_gateway.main.id)
    error_message = "The subnet must reach the internet."
  }

  assert {
    condition     = aws_eip.server.domain == "vpc"
    error_message = "There must be a fixed address."
  }
}

run "open" {
  command = plan

  variables {
    public = true
  }

  assert {
    condition = toset([
      for r in aws_vpc_security_group_ingress_rule.public :
      "${r.ip_protocol} ${r.from_port}-${r.to_port} ${r.cidr_ipv4}"
      ]) == toset([
      "tcp 80-80 0.0.0.0/0",
      "tcp 443-443 0.0.0.0/0",
      "tcp 2016-2016 0.0.0.0/0",
    ])
    error_message = "Exactly TCP 80, 443 and 2016 must be open to the internet."
  }

  assert {
    condition = alltrue([
      for r in aws_vpc_security_group_ingress_rule.public :
      r.cidr_ipv6 == null && r.security_group_id == aws_security_group.server.id
    ])
    error_message = "The rules belong to the server's group and none is for IPv6."
  }
}

run "domain_with_scheme" {
  command = plan

  variables {
    domain = "https://supla.example.org"
  }

  expect_failures = [var.domain]
}

run "domain_with_port" {
  command = plan

  variables {
    domain = "supla.example.org:443"
  }

  expect_failures = [var.domain]
}

run "email_without_at" {
  command = plan

  variables {
    owner_email = "owner.example.org"
  }

  expect_failures = [var.owner_email]
}

run "short_commit" {
  command = plan

  variables {
    first_commit = "0123456"
  }

  expect_failures = [var.first_commit]
}

run "commit_not_hex" {
  command = plan

  variables {
    first_commit = "g123456789abcdef0123456789abcdef01234567"
  }

  expect_failures = [var.first_commit]
}
