# Review — own-server-aws

Status: open
Reads: docs/sdd/plan/own-server-aws.md

## Departures

- T1
  - Planned: "Files: `.github/workflows/server.yml`" and "If an image does not run on arm64, stop and report".
  - Done: the arm64 job failed in `just server-check`, not on an image: Compose 2.40.3 applies the mail sender check
          without `MAILER_DSN`. The check is dropped (design revision 3), and `server/stack/test/config.sh`, written
          first, now expects a mail service without a sender to resolve to `supla@<domain>`. `just server-check` and
          `just server-test` were also run once with Compose 2.40.3 on the development computer.
  - Why: Ubuntu 24.04, which the server gets, has Compose 2.40.3, so the stack would not start without a sender.
  - Files: `server/stack/compose.yml`, `server/stack/test/config.sh`, `server/stack/.env.example`, `server/stack/README.md`
- T2
  - Planned: "`source.sh`: no 12-digit number, no e-mail or domain outside the allowed examples and AWS's own, no public
          IPv4 address".
  - Done: it also allows `registry.terraform.io`. It looks for domains with any ending only in `*.example`, `*.hcl`,
          `*.md` and the strings and comments of Terraform code, leaving out file names and instance types; elsewhere,
          the `*.sh` and `*.py` files included, only under a list of common endings. It fails on a binary file, searches
          the tree for the `domain` and `owner_email` of a real `terraform.tfvars`, and checks that `*.tf` declares
          incoming rules only once, as `aws_vpc_security_group_ingress_rule.public`. `server.yml` also starts on a
          change of `.gitignore`, which design §10 does not list among the triggers.
  - Why: the lock file names the registry; a pattern for every ending would match references and names in code; a saved
          plan is a zip, which a text search skips; `terraform test` sees only the rules it names, so another rule
          resource would pass it; `source.sh` tests `.gitignore`.
          The commit hook reads only the first line of the task's `Files:` entry, so the task's other files are listed
          here.
  - Files: `server/aws/.terraform.lock.hcl`, `server/aws/terraform.tfvars.example`, `server/aws/backend.hcl.example`, `server/aws/tests/network.tftest.hcl`, `server/aws/tests/source.sh`, `.gitignore`, `justfile`, `.github/workflows/server.yml`

## Findings

none

## Summary

—
