# Research brief — ci-aws-runner

Status: draft
Feature: ci-aws-runner · Tier: L1 (docs/sdd/psp.md)
Research type: **mixed** (internal: the repo's CI workflows, ADR-0004 and the mobile-app-foundation CI evidence;
external: AWS and GitHub documentation, open-source runner projects, pricing)

Classification self-check: the question names external products and services (AWS CodeBuild, EC2, the
github-aws-runners Terraform module, GitHub larger runners) and asks for pricing and capabilities → requires web
research → type set to mixed.

## Goal

The engineer wants a self-hosted GitHub Actions runner on AWS that starts only when a job is queued and costs nothing
when idle, for the private repository `lsawicki-cdv/ostoja`. The immediate driver is the `ux` workflow (Patrol UX
suite on an Android emulator), which does not fit GitHub's standard hosted runner for private repositories.

## Research questions

1. **AWS CodeBuild-hosted GitHub Actions runners**: how they are triggered (webhook, per job), scale to zero, compute
   types, whether any compute type exposes KVM / nested virtualization or allows a custom image with the Android SDK,
   connection to GitHub (GitHub App, OAuth, PAT), pricing.
2. **github-aws-runners/terraform-aws-github-runner** (originally philips-labs): architecture (webhook → API Gateway →
   Lambda → ephemeral EC2, spot or on-demand), scale to zero, GitHub App permissions, maintenance status, cost of the
   always-on parts.
3. **KVM on EC2**: which instance types expose KVM — bare metal (`*.metal`) and any EC2 nested-virtualization support
   as of 2026 — with on-demand and spot hourly cost and typical boot time, for an x86_64 Android emulator.
4. **Simpler alternatives**: a stopped EC2 instance started by a webhook-triggered Lambda; Actions Runner Controller
   on EKS; GitHub larger hosted runners for comparison (price, KVM availability for private repos).
5. **Security** of each option: registration and just-in-time (JIT) tokens, GitHub App vs PAT, ephemeral runners,
   IAM least privilege, webhook secret validation, network exposure, GitHub's guidance on self-hosted runners (repo is
   private).
6. **Cost** for this project's expected usage: a few PR runs per day of about 15–30 minutes each.

## Scope

- Included: the four options above; GitHub and AWS public docs; the module's repository; the repo's
  `.github/workflows/{ci,ux}.yml`, `docs/adr/0004-github-actions-as-ci.md`, and the T17 CI evidence in
  `docs/sdd/review/mobile-app-foundation.md`.
- Excluded: choosing an option (design phase); writing infrastructure code; non-AWS clouds; macOS/iOS runners.
- Constraints: every finding cites a URL (with access date) or a repo path:line. Pricing must name the region and the
  date it was read. The aws-mcp server failed to connect in this session, so AWS facts come from public docs.
- Region: eu-north-1 (Stockholm), engineer's choice on 2026-11-12.
- Open questions for the engineer (non-blocking): AWS account, monthly budget, whether infrastructure as code
  (Terraform, CDK) is preferred.

## Success criteria

- A comparison table of the options: trigger, idle cost, per-run cost, KVM support, setup effort, maintenance, and
  security model.
- A clear, evidenced answer to "can this option run the Android emulator with KVM?" for each option.
- A cost estimate per option for the stated usage.
- Security notes per option that the threat model can build on.
