# AWS General Reference, "Amazon SES endpoints and quotas", table "DKIM domains": these regions have their own zone.
locals {
  dkim_regions = [
    "af-south-1", "ap-east-2", "ap-northeast-3", "ap-south-2", "ap-southeast-3", "ap-southeast-4", "ap-southeast-5",
    "ap-southeast-6", "ap-southeast-7", "ca-west-1", "eu-central-2", "eu-south-1", "eu-south-2", "il-central-1",
    "me-central-1", "mx-central-1", "us-gov-east-1",
  ]
  dkim_zone = contains(local.dkim_regions, var.region) ? "dkim.${var.region}.amazonses.com" : "dkim.amazonses.com"
}

# Made by hand in the domain's zone, which is in another account.
output "dns_entries" {
  value = concat(
    [{ name = var.domain, type = "A", ttl = 300, value = aws_eip.server.public_ip }],
    [for token in aws_sesv2_email_identity.domain.dkim_signing_attributes[0].tokens : {
      name  = "${token}._domainkey.${var.domain}"
      type  = "CNAME"
      ttl   = 300
      value = "${token}.${local.dkim_zone}"
    }],
  )
}
