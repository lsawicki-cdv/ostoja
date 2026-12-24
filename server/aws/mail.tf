# Nothing waits for SES to confirm the domain: its DNS entries are added after the apply.
resource "aws_sesv2_email_identity" "domain" {
  email_identity = var.domain

  # The plan tests can mock SES's three tokens only when this block is written.
  dkim_signing_attributes {
    next_signing_key_length = "RSA_2048_BIT"
  }
}

resource "aws_sesv2_email_identity" "owner" {
  email_identity = var.owner_email
}

resource "aws_iam_user" "mail" {
  name = "ostoja-mail"
}

# While SES is restricted, it may check the right against the receiver too, so both identities are named.
resource "aws_iam_user_policy" "mail" {
  name = "ostoja-mail"
  user = aws_iam_user.mail.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Action    = "ses:SendRawEmail"
        Resource  = [aws_sesv2_email_identity.domain.arn, aws_sesv2_email_identity.owner.arn]
        Condition = { StringLike = { "ses:FromAddress" = "*@${var.domain}" } }
      },
    ]
  })
}

resource "aws_iam_access_key" "mail" {
  user = aws_iam_user.mail.name
}

# What the server adds to its .env. Port 465 is encrypted from the start; on 587 Supla's mailer would send
# unencrypted if STARTTLS were not offered.
resource "aws_ssm_parameter" "mail" {
  name = "/ostoja/mail"
  type = "SecureString"
  value = join("\n", [
    "MAILER_DSN=smtp://${urlencode(aws_iam_access_key.mail.id)}:${urlencode(aws_iam_access_key.mail.ses_smtp_password_v4)}@email-smtp.${var.region}.amazonaws.com:465",
    "SUPLA_MAILER_FROM=supla@${var.domain}",
  ])
}
