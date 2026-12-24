mock_provider "aws" {
  override_during = plan

  # Made up, with the characters a URL has to encode.
  mock_resource "aws_iam_access_key" {
    defaults = {
      id                   = "made+up/user="
      secret               = "made+up/secret="
      ses_smtp_password_v4 = "made+up/pass="
    }
  }
  mock_resource "aws_eip" {
    defaults = { public_ip = "192.0.2.10" }
  }
}

# The two identities are of one type, and need their own ids.
override_resource {
  target          = aws_sesv2_email_identity.domain
  override_during = plan
  values = {
    arn                     = "arn:aws:ses:mock:domain"
    dkim_signing_attributes = { tokens = ["token1", "token2", "token3"] }
  }
}

override_resource {
  target          = aws_sesv2_email_identity.owner
  override_during = plan
  values = {
    arn = "arn:aws:ses:mock:owner"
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

run "identities_and_sending_right" {
  command = plan

  assert {
    condition = (aws_sesv2_email_identity.domain.email_identity == "supla2.example.org"
    && aws_sesv2_email_identity.owner.email_identity == "owner2@example.org")
    error_message = "The domain and the owner's address must be SES identities."
  }

  assert {
    condition = (aws_iam_user_policy.mail.user == aws_iam_user.mail.name
    && aws_iam_access_key.mail.user == aws_iam_user.mail.name)
    error_message = "The right and the key must belong to the mail user."
  }

  assert {
    condition = jsondecode(aws_iam_user_policy.mail.policy) == jsondecode(jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Effect    = "Allow"
        Action    = "ses:SendRawEmail"
        Resource  = ["arn:aws:ses:mock:domain", "arn:aws:ses:mock:owner"]
        Condition = { StringLike = { "ses:FromAddress" = "*@supla2.example.org" } }
      }]
    }))
    error_message = "The user may only send, and only from addresses of the domain."
  }
}

run "mail_parameter" {
  command = plan

  assert {
    condition     = aws_ssm_parameter.mail.name == "/ostoja/mail" && aws_ssm_parameter.mail.type == "SecureString"
    error_message = "The mail settings must be an encrypted parameter."
  }

  # Port 465 is encrypted from the first byte; on others the mailer encrypts only if the other side offers it.
  assert {
    condition = aws_ssm_parameter.mail.value == join("\n", [
      "MAILER_DSN=smtp://made%2Bup%2Fuser%3D:made%2Bup%2Fpass%3D@email-smtp.eu-west-1.amazonaws.com:465",
      "SUPLA_MAILER_FROM=supla@supla2.example.org",
    ])
    error_message = "The parameter must hold the URL-encoded DSN and a sender of the domain."
  }
}

run "dns_entries" {
  command = plan

  assert {
    condition = jsonencode(output.dns_entries) == jsonencode(concat(
      [{ name = "supla2.example.org", ttl = 300, type = "A", value = "192.0.2.10" }],
      [for t in ["token1", "token2", "token3"] : {
        name  = "${t}._domainkey.supla2.example.org"
        ttl   = 300
        type  = "CNAME"
        value = "${t}.dkim.amazonses.com"
      }],
    ))
    error_message = "The entries to make are one A entry and SES's three CNAME entries."
  }

  assert {
    condition     = !strcontains(jsonencode(output.dns_entries), "made")
    error_message = "No output may hold the mail key."
  }
}

# In some regions SES signs under a zone of the region.
run "dkim_zone_of_the_region" {
  command = plan

  variables {
    region            = "eu-south-1"
    availability_zone = "eu-south-1b"
  }

  assert {
    condition = [for e in output.dns_entries : e.value if e.type == "CNAME"] == [
      for t in ["token1", "token2", "token3"] : "${t}.dkim.eu-south-1.amazonses.com"
    ]
    error_message = "In eu-south-1 the CNAME entries must point into the region's DKIM zone."
  }
}
