#!/usr/bin/env bash
# The repository is public: no account number, address or private name in server/aws.
set -euo pipefail
cd "$(dirname "$0")/../../.."

mapfile -d '' files < <(git ls-files -z --cached --others --exclude-standard -- server/aws)
[ "${#files[@]}" -gt 0 ] || { echo "source.sh: no files under server/aws" >&2; exit 1; }
failed=0

# report <what> <pattern> <allowed>: every match of <pattern> must match <allowed> as a whole.
report() {
    local bad
    bad=$(grep -IHnoiE -- "$2" "${files[@]}" | grep -viE "^[^:]+:[0-9]+:[^[:alnum:]]?($3)[^[:alnum:]]?\$" || true)
    [ -z "$bad" ] || { printf '%s:\n%s\n' "$1" "$bad" >&2; failed=1; }
}

report "12-digit number" '(^|[^[:alnum:]])[0-9]{12}([^[:alnum:]]|$)' 'none'

# AWS's own names, and the registry that the lock file names.
names='([a-z0-9-]+\.)*(example\.(org|com|net)|amazonaws\.com|amazon\.com|amazonses\.com)|registry\.terraform\.io'
report "e-mail address" '[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}' "[a-z0-9._%+-]+@($names)"
# Only common endings, or every Terraform reference would count as a domain.
endings='com|net|org|edu|info|biz|pl|eu|de|uk|io|dev|app|cloud|xyz|online|site|tech|me|co|us|cc|tv|space|shop|store'
report "domain" "\\b([a-z0-9-]+\\.)+($endings)\\b" "$names"

# Private, loopback, link-local, "anywhere" and documentation addresses are not public.
private='(10|127)(\.[0-9]+){3}|172\.(1[6-9]|2[0-9]|3[01])(\.[0-9]+){2}|(192\.168|169\.254)(\.[0-9]+){2}'
private+='|0\.0\.0\.0|(192\.0\.2|198\.51\.100|203\.0\.113)\.[0-9]+'
report "public IPv4 address" '\b([0-9]{1,3}\.){3}[0-9]{1,3}\b' "$private"

# The tests see only the rules they name, so no other way in may be declared.
ways=$(grep -hE '^resource "aws_(vpc_security_group_ingress_rule|security_group_rule|default_security_group|network_acl)' "${files[@]}" || true)
[ "$ways" = 'resource "aws_vpc_security_group_ingress_rule" "public" {' ] ||
    { printf 'incoming rules must be declared only once, as "public":\n%s\n' "$ways" >&2; failed=1; }

for f in terraform.tfvars backend.hcl terraform.tfstate terraform.tfstate.backup server.tfplan tfplan \
    .terraform/x .terraform-check/x state/terraform.tfvars state/terraform.tfstate state/.terraform/x; do
    git check-ignore -q --no-index "server/aws/$f" || { echo "not ignored by git: server/aws/$f" >&2; failed=1; }
done
for f in terraform.tfvars.example backend.hcl.example .terraform.lock.hcl state/.terraform.lock.hcl; do
    ! git check-ignore -q --no-index "server/aws/$f" || { echo "ignored by git: server/aws/$f" >&2; failed=1; }
done

exit "$failed"
