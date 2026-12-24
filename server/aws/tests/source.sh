#!/usr/bin/env bash
# The repository is public: no account number, address or private name in server/aws.
set -euo pipefail
cd "$(dirname "$0")/../../.."

mapfile -d '' files < <(git ls-files -z --cached --others --exclude-standard -- server/aws)
[ "${#files[@]}" -gt 0 ] || { echo "source.sh: no files under server/aws" >&2; exit 1; }
failed=0

# A saved plan is a zip, which the searches below would skip.
for f in "${files[@]}"; do
    if [ -s "$f" ] && ! grep -Iq '' "$f"; then echo "binary file: $f" >&2; failed=1; fi
done

# check <what> <allowed>: every "file:line:match" read must have a match that <allowed> covers as a whole.
check() {
    local bad
    bad=$(grep -viE "^[^:]+:[0-9]+:[^[:alnum:]]?($2)[^[:alnum:]]?\$" || true)
    [ -z "$bad" ] || { printf '%s:\n%s\n' "$1" "$bad" >&2; failed=1; }
}
# report <what> <pattern> <allowed>: check every match of <pattern> in the files.
report() { check "$1" "$3" < <(grep -IHnoiE -- "$2" "${files[@]}"); }

report "12-digit number" '(^|[^[:alnum:]])[0-9]{12}([^[:alnum:]]|$)' 'none'

# AWS's own names, the registry that the lock file names, where the server fetches the repository from, and Ubuntu's
# package of Docker.
names='([a-z0-9-]+\.)*(example\.(org|com|net)|amazonaws\.com|amazon\.com|amazonses\.com)|registry\.terraform\.io|github\.com|docker\.io'
report "e-mail address" '[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}' "[a-z0-9._%+-]+@($names)"
# Only common endings, or every reference in code would count as a domain.
endings='com|net|org|edu|info|biz|pl|eu|de|uk|io|dev|app|cloud|xyz|online|site|tech|me|co|us|cc|tv|space|shop|store'
report "domain" "\\b([a-z0-9-]+\\.)+($endings)\\b" "$names"

# Any ending, where there are no references: texts, and the strings, comments and heredocs of Terraform code.
any='\b([a-z0-9-]+\.)+[a-z]{2,}\b'
# File names and instance types.
not_domains='([a-z0-9-]+\.)+(tf|tfvars|tfstate|tftpl|hcl|sh|py|md|json|yml|env|example|service|timer|small)'
text=() code=()
for f in "${files[@]}"; do
    case $f in
    *.tf | *.tftest.hcl) code+=("$f") ;;
    *.example | *.hcl | *.md | *.tftpl) text+=("$f") ;;
    esac
done
# The lines of block comments and heredoc bodies, which a search line by line cannot tell from code.
blocks='
FNR == 1 { block = 0; end = "" }
function out(part) { print FILENAME ":" FNR ":" part }
end != "" { word = $0; gsub(/[[:space:]]/, "", word); if (word == end) end = ""; else out($0); next }
block { out($0); if (index($0, "*/")) block = 0; next }
{
    s = $0
    gsub(/"([^"\\]|\\.)*"/, "\"\"", s)
    while (match(s, /#|\/\/|\/\*/) && substr(s, RSTART, 2) == "/*") {
        s = substr(s, RSTART + 2)
        n = index(s, "*/")
        out(n ? substr(s, 1, n - 1) : s)
        if (!n) { block = 1; next }
        s = substr(s, n + 2)
    }
    if (s !~ /#|\/\// && match(s, /<<-?[A-Za-z_][A-Za-z0-9_-]*[[:space:]]*$/)) {
        end = substr(s, RSTART)
        sub(/^<<-?/, "", end)
        gsub(/[[:space:]]/, "", end)
    }
}'
# A grep without a match must not end the script.
text_hits=$(grep -IHnoiE -- "$any" "${text[@]}" /dev/null || true)
code_hits=$(
    {
        grep -IHnoE '"([^"\\]|\\.)*"|(#|//).*' "${code[@]}" /dev/null || true
        awk "$blocks" "${code[@]}" /dev/null
    } |
        while IFS=: read -r file line part; do
            sed -E 's/\$\{[^}]*\}//g' <<<"$part" | { grep -oiE -- "$any" || true; } | sed "s|^|$file:$line:|"
        done
)
# Both kinds of file hold the example domain: without it the match above has stopped working.
for hits in "$text_hits" "$code_hits"; do
    [[ $hits == *example.org* ]] || { echo "source.sh: the any-ending match misses example.org" >&2; failed=1; }
done
check "domain" "$names|$not_domains" < <(printf '%s\n' "$text_hits" "$code_hits")

# The real domain and address, where there is a setup, must not be anywhere in the tree.
if [ -f server/aws/terraform.tfvars ]; then
    for name in domain owner_email; do
        value=$(sed -nE "s/^[[:space:]]*$name[[:space:]]*=[[:space:]]*\"([^\"]+)\".*/\1/p" server/aws/terraform.tfvars)
        [ -n "$value" ] || continue
        # CLAUDE.md names the commit author's address on purpose.
        skip=()
        [ "$name" != owner_email ] || skip=(':(exclude)CLAUDE.md')
        # git grep answers 1 when there is no match. Only file names: the value is private.
        hits=$(git grep --untracked -liF -e "$value" -- "${skip[@]}") || [ $? -eq 1 ]
        [ -z "$hits" ] || { printf '%s from terraform.tfvars is in:\n%s\n' "$name" "$hits" >&2; failed=1; }
    done
fi

# Private, loopback, link-local, "anywhere" and documentation addresses are not public.
private='(10|127)(\.[0-9]+){3}|172\.(1[6-9]|2[0-9]|3[01])(\.[0-9]+){2}|(192\.168|169\.254)(\.[0-9]+){2}'
private+='|0\.0\.0\.0|(192\.0\.2|198\.51\.100|203\.0\.113)\.[0-9]+'
report "public IPv4 address" '\b([0-9]{1,3}\.){3}[0-9]{1,3}\b' "$private"

# The tests see only the rules they name, so no other way in may be declared.
ways=$(grep -hE '^resource "aws_(vpc_security_group_ingress_rule|security_group_rule|default_security_group|network_acl)' "${files[@]}" || true)
[ "$ways" = 'resource "aws_vpc_security_group_ingress_rule" "public" {' ] ||
    { printf 'incoming rules must be declared only once, as "public":\n%s\n' "$ways" >&2; failed=1; }

# The tests see only the outputs they name, and an output is printed or kept for others to read.
outputs=$(grep -hE '^output ' "${files[@]}" || true)
[ "$outputs" = 'output "dns_entries" {' ] ||
    { printf 'the only output is "dns_entries":\n%s\n' "$outputs" >&2; failed=1; }
! grep -nE 'nonsensitive\(' "${files[@]}" /dev/null | grep -E '^[^:]+\.tf:' >&2 ||
    { echo "a sensitive value is made public" >&2; failed=1; }

# Nor another right of the mail user.
rights=$(grep -hE '^resource "aws_(iam_user_policy|iam_policy_attachment|iam_user_group|iam_group_membership)' \
    "${files[@]}" || true)
[ "$rights" = 'resource "aws_iam_user_policy" "mail" {' ] ||
    { printf 'the mail user has one right, "mail":\n%s\n' "$rights" >&2; failed=1; }

# Nor another right of a role: the tests see only the policies they name.
rights=$(grep -hE '^resource "aws_iam_(role_polic|policy_attachment)|^[[:space:]]*(managed_policy_arns|inline_policy)\b' \
    "${files[@]}" | sort || true)
[ "$rights" = $'resource "aws_iam_role_policy" "backup" {\nresource "aws_iam_role_policy" "server" {' ] ||
    { printf 'each role has one right, its own policy:\n%s\n' "$rights" >&2; failed=1; }

# The DNS entries are added after the apply, so it must not wait for SES to see them.
! grep -nE '^resource "aws_ses[a-z0-9_]*verification' "${files[@]}" /dev/null >&2 ||
    { echo "a resource waits for SES's confirmation" >&2; failed=1; }

# The tests do not see a lifecycle block. in_block <file> <resource> <line>: the resource has this line.
in_block() {
    sed -n "/^resource $2 {\$/,/^}/p" "$1" | grep -qE "^[[:space:]]*$3[[:space:]]*\$" ||
        { echo "$1: $2 lacks: $3" >&2; failed=1; }
}
in_block server/aws/state/main.tf '"aws_s3_bucket" "state"' 'prevent_destroy *= *true'
in_block server/aws/data.tf '"aws_ebs_volume" "data"' 'prevent_destroy *= *true'
in_block server/aws/data.tf '"aws_ebs_volume" "data"' 'ignore_changes *= *\[snapshot_id\]'

for f in terraform.tfvars backend.hcl terraform.tfstate terraform.tfstate.backup server.tfplan tfplan \
    terraform.tfvars.json prod.auto.tfvars.json prod.tfvars.json terraform.tfvars.bak 'terraform.tfvars~' \
    backend-prod.hcl prod.tfbackend state.json plan.out ostoja.plan tfplan.binary \
    .terraform/x .terraform-check/x state/terraform.tfvars state/terraform.tfstate state/.terraform/x \
    state/terraform.tfvars.json state/plan.out; do
    git check-ignore -q --no-index "server/aws/$f" || { echo "not ignored by git: server/aws/$f" >&2; failed=1; }
done
for f in terraform.tfvars.example backend.hcl.example .terraform.lock.hcl state/.terraform.lock.hcl \
    state/terraform.tfvars.example state/backend.hcl.example; do
    ! git check-ignore -q --no-index "server/aws/$f" || { echo "ignored by git: server/aws/$f" >&2; failed=1; }
done

exit "$failed"
