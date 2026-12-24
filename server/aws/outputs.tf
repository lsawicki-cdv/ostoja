# Made by hand in the domain's zone, which is in another account.
output "dns_entries" {
  value = concat(
    [{ name = var.domain, type = "A", ttl = 300, value = aws_eip.server.public_ip }],
    [for token in aws_sesv2_email_identity.domain.dkim_signing_attributes[0].tokens : {
      name  = "${token}._domainkey.${var.domain}"
      type  = "CNAME"
      ttl   = 300
      value = "${token}.dkim.amazonses.com"
    }],
  )
}
