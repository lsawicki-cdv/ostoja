# Findings: AWS hosting options and monthly cost (`aws-hosting`)

Gathered 2026-12-24. All URLs read on 2026-12-24. Public pages and public price files only; no AWS account, CLI or
signed call. This file records facts and trade-offs and recommends nothing. "Inferred" marks a claim that no source
states. Sizes of 2, 4 and 8 GB are priced so that synthesis can apply the needs found by `stack`.

## 1. Requirements the options are judged against

From the brief and plan: cloud and server share a Unix control socket; devices connect with raw TCP and TLS on
2015/2016; browsers on 443; data must persist; the public address must stay the same. The local development compose
file names MariaDB 11.7.2 and TimescaleDB `2.20.1-pg17`
(`/home/lsawicki/Projects/CDV/supla/supla-cloud/docker-compose.yml:3` and `:17`, checkout `099f50f73`). Whether the
released stack uses them is for `stack`. Confidence: high for the file.

## 2. Options and fit

| Option | Shared socket | Raw TCP 2015/2016 | Stable public address | Persistent disk | Verdict |
|---|---|---|---|---|---|
| One EC2 instance with Docker | yes (one host, inferred) | yes (inferred) | yes, Elastic IP | EBS | fits |
| Lightsail instance with Docker | yes (inferred) | yes, firewall takes any TCP port | yes, static IP | included SSD | fits |
| ECS on EC2 | yes, bind mount or host path | yes in bridge/host mode (inferred) | yes, on the instance (inferred) | host path on EBS | fits |
| ECS on Fargate | yes within one task (socket use inferred) | yes | only behind a Network Load Balancer | EFS; service EBS volumes are deleted with the task | fits with limits |
| ECS Managed Instances | likely (not studied further) | not verified | not verified | EBS per task not preserved | not priced |
| EKS | likely (inferred) | yes (inferred) | needs extra parts (inferred) | EBS | works, adds about $73/month |
| Lightsail container service | - | no: HTTPS only | domain name | none stated | does not fit |
| App Runner | - | - | - | - | closed to new customers |
| ECS Express Mode | - | no (inferred: it provisions an ALB) | - | - | does not fit |
| Lambda | - | no inbound TCP listener (inferred) | - | - | does not fit |

Evidence:

- Lightsail firewall: any port 0-65535, TCP or UDP, source address limits; new Linux instances open 22 and 80 to
  everyone by default.
  https://docs.aws.amazon.com/lightsail/latest/userguide/understanding-firewall-and-port-mappings-in-amazon-lightsail.html
  Confidence: high.
- Elastic IP stays with the account until released, can be moved to another instance, and is charged whether in use or
  not. https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/elastic-ip-addresses-eip.html Confidence: high.
- ECS bind mounts share data between containers of one task on EC2 and Fargate; data goes when the task stops unless an
  EC2 host `sourcePath` is set. https://docs.aws.amazon.com/AmazonECS/latest/developerguide/bind-mounts.html
  Confidence: high for sharing; medium that a Unix socket works on it (ordinary Linux behaviour, not stated; spike).
- ECS `awsvpc` mode on EC2 gives task interfaces no public IP address, so such a task would need a load balancer or
  NAT. Using bridge or host mode to avoid that is inferred.
  https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task-networking-awsvpc.html Confidence: high / medium.
- Fargate: a public IP on the task interface is optional; no fixed or Elastic IP can be given to a task, AWS points to
  a Network Load Balancer with Elastic IPs.
  https://docs.aws.amazon.com/AmazonECS/latest/developerguide/fargate-task-networking.html and
  https://repost.aws/knowledge-center/ecs-fargate-static-elastic-ip-address (the second read through search results
  only). Confidence: high.
- ECS task EBS volumes: at most one, always new (a snapshot can seed it), and volumes of service tasks are always
  deleted when the task stops. https://docs.aws.amazon.com/AmazonECS/latest/developerguide/ebs-volumes.html
  Confidence: high. A database on EBS therefore does not survive a Fargate service redeploy.
- Fargate offers EFS, EBS and bind mounts only; no `privileged`; x86_64 and ARM64.
  https://docs.aws.amazon.com/AmazonECS/latest/developerguide/fargate-tasks-services.html Confidence: high.
- EFS is NFS 4.x with advisory locks only and lists several unsupported features.
  https://docs.aws.amazon.com/efs/latest/ug/limits.html Confidence: high. That MariaDB or PostgreSQL on EFS is a risk
  for latency and locking is inferred; not tested.
- Lightsail container services: the public endpoint "supports HTTPS only", no TCP or UDP, one public container.
  https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-container-services.html Confidence: high.
- App Runner is closed to new customers; ECS Express Mode provisions Fargate with an Application Load Balancer.
  https://docs.aws.amazon.com/apprunner/latest/dg/apprunner-availability-change.html Confidence: high.
- EKS control plane: $0.10 per cluster-hour in standard support ($0.60 extended). 0.10 x 730 = $73.00.
  https://aws.amazon.com/eks/pricing/ Confidence: high. No EKS total was built.
- ECS has no extra charge on EC2; Managed Instances add a per-instance management fee.
  https://aws.amazon.com/ecs/pricing/ Confidence: high.

## 3. Architectures and CPU

- `t4g` is Arm (Graviton2): https://aws.amazon.com/ec2/instance-types/t4/ . `t3`/`t3a` are x86 (Intel/AMD threads):
  https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/burstable-credits-baseline-concepts.html . Fargate has both.
  Using `t4g` or Fargate ARM needs arm64 images (`stack`). Confidence: high.
- Lightsail's processor architecture: **not confirmed** by the pages read. It is commonly x86_64 only; that is not
  verified here.
- `t3a` has no Linux on-demand row in the eu-north-1 file, so it is not priced there.
- Baseline per vCPU (2 vCPUs): EC2 `t3`/`t4g` small 20%, medium 20%, large 30% (burstable page above). Lightsail 2 GB
  20%, 4 GB 20%, 8 GB 30%
  (https://docs.aws.amazon.com/lightsail/latest/userguide/baseline-cpu-performance.html). Confidence: high.
- EC2 `t3`/`t4g` start in unlimited mode: average CPU above baseline over 24 h is billed, `t3` $0.05 and `t4g` $0.04
  per vCPU-hour in both regions (EC2 price files). Worst case for `t3.medium` with both vCPUs at 100% all month:
  (2.0 - 0.4) x 730 x 0.05 = $58.40 extra. Standard mode throttles instead. Lightsail spends burst capacity and has a
  fixed price. Whether this stack idles below the baseline with one household is inferred as likely, not measured.

## 4. Unit prices

Sources (public price list files, CSV), all under `https://pricing.us-east-1.amazonaws.com/offers/v1.0/aws/`
`<offer>/current/<region>/index.csv`:

| Offer | Publication date |
|---|---|
| AmazonEC2 (instances, EBS, snapshots, CPU credits) | 2026-12-23 |
| AmazonLightsail | 2026-12-07 |
| AmazonVPC (public IPv4) | 2026-12-14 |
| AmazonECS (Fargate) | 2026-12-10 |
| AWSELB (Network Load Balancer) | 2026-12-10 |
| AmazonEFS | 2026-12-10 |
| AmazonRDS | 2026-12-18 |
| AWSDataTransfer | 2026-12-16 |
| AmazonRoute53 | 2026-12-10 |

Savings Plans:
`https://pricing.us-east-1.amazonaws.com/savingsPlan/v1.0/aws/AWSComputeSavingsPlan/20261223202952/<region>/index.json`
(published 2026-12-23). Downloaded files were deleted after use. Confidence for all unit prices: high.

| Item (USD) | eu-north-1 | eu-central-1 |
|---|---|---|
| EC2 t3.small / medium / large, per hour | 0.0216 / 0.0432 / 0.0864 | 0.0240 / 0.0480 / 0.0960 |
| EC2 t4g.small / medium / large, per hour | 0.0172 / 0.0344 / 0.0688 | 0.0192 / 0.0384 / 0.0768 |
| EBS gp3, GB-month | 0.0836 | 0.0952 |
| EBS snapshot, GB-month | 0.0475 | 0.0540 |
| Public IPv4 (in use or idle), hour | 0.005 | 0.005 |
| Fargate x86 vCPU-h / GB-h | 0.0445 / 0.0049 | 0.04656 / 0.00511 |
| Fargate ARM vCPU-h / GB-h | 0.0356 / 0.00392 | 0.03725 / 0.00409 |
| NLB hour / LCU-hour | 0.02394 / 0.0057 | 0.0270 / 0.0060 |
| EFS Standard, GB-month | 0.30 | 0.36 |
| Internet egress after the free 100 GB, GB | 0.09 | 0.09 |
| Route 53 hosted zone, month | 0.50 | 0.50 |

- The first 100 GB a month of internet egress is free, counted across all regions and services (AWSDataTransfer file,
  `Global-DataTransfer-Out-Bytes`). One household is inferred to stay far below it, so traffic is counted as $0.
- Route 53 standard queries: $0.40 per million (https://aws.amazon.com/route53/pricing/), counted as $0.
- VPC page confirms $0.005 for in-use and idle addresses: https://aws.amazon.com/vpc/pricing/

## 5. Monthly totals

Assumptions (all chosen here, not measured): 730 hours; EC2 disk 30 GB gp3; 20 GB of stored snapshot data; EFS 20 GB;
traffic under 100 GB; one public IPv4; one hosted zone; no tax; no domain fee; no CloudWatch, mail or surplus CPU.

### 5.1 EC2 (also ECS on EC2, same price)

Fixed part = disk + snapshots + IPv4 + zone.
eu-north-1: 30 x 0.0836 + 20 x 0.0475 + 730 x 0.005 + 0.50 = 2.51 + 0.95 + 3.65 + 0.50 = **7.61**.
eu-central-1: 30 x 0.0952 + 20 x 0.054 + 3.65 + 0.50 = 2.86 + 1.08 + 3.65 + 0.50 = **8.09**.
Total = hourly price x 730 + fixed. Traffic 0.

On demand:

| Instance (GB) | eu-north-1: compute + 7.61 | eu-central-1: compute + 8.09 |
|---|---|---|
| t4g.small (2, arm64) | 12.56 = **20.16** | 14.02 = **22.10** |
| t3.small (2) | 15.77 = **23.38** | 17.52 = **25.61** |
| t4g.medium (4, arm64) | 25.11 = **32.72** | 28.03 = **36.12** |
| t3.medium (4) | 31.54 = **39.14** | 35.04 = **43.13** |
| t4g.large (8, arm64) | 50.22 = **57.83** | 56.06 = **64.15** |
| t3.large (8) | 63.07 = **70.68** | 70.08 = **78.17** |

One-year commitment, no upfront (total per month):

| Instance | eu-north-1: EC2 Instance SP or standard RI / Compute SP | eu-central-1: same |
|---|---|---|
| t4g.small | 15.57 / 17.90 | 16.92 / 19.69 |
| t3.small | 17.54 / 20.53 | 19.11 / 22.61 |
| t4g.medium | 23.52 / 28.19 | 25.75 / 31.37 |
| t3.medium | 27.46 / 33.45 | 30.13 / 37.14 |
| t4g.large | 39.36 / 48.71 | 43.42 / 54.66 |
| t3.large | 47.32 / 59.22 | 52.25 / 66.19 |

Example: t4g.medium, eu-north-1, RI: 0.0218 x 730 + 7.61 = 23.52. Three-year and upfront terms were not priced.

### 5.2 Lightsail instance with public IPv4

Bundle prices are the same in both regions. Source: price files (`BundleUsage`) and
https://aws.amazon.com/lightsail/pricing/ (hourly rate capped monthly: 0.01612, 0.03225, 0.05913 per hour).
Included: public IPv4, static IP, 2 vCPUs, SSD and a transfer allowance. Extra: snapshots 20 GB x 0.05 = 1.00; DNS
0.50 (Route 53; Lightsail's own DNS zones were not checked).

| Bundle | SSD / transfer | Total |
|---|---|---|
| 2 GB $12 | 60 GB / 3 TB | 12 + 1.00 + 0.50 = **13.50** |
| 4 GB $24 | 80 GB / 4 TB | 24 + 1.00 + 0.50 = **25.50** |
| 8 GB $44 | 160 GB / 5 TB | 44 + 1.00 + 0.50 = **45.50** |

- Transfer allowance counts both directions; only outbound overage is billed, $0.09/GB (pricing page).
- No commitment discount was found for Lightsail (absence on the pages read; inferred).
- A load balancer ($18) is not needed for one instance.

### 5.3 Fargate (one task holding all containers, database on EFS)

Compute = (vCPU x vCPU price + GB x GB price) x 730. Valid sizes include 0.5 vCPU/2 GB, 1/4 and 2/8 (task page
above). 20 GB ephemeral storage is included.

- "Changing address" total = compute + EFS (20 x 0.30 = 6.00 or 20 x 0.36 = 7.20) + task IPv4 3.65 + zone 0.50. The
  address changes when the task is replaced, so it does not meet the stable-address requirement without extra DNS
  automation (inferred).
- "Stable address" total = the above + NLB hours (17.48 or 19.71) + 0.1 LCU assumed (0.42 or 0.44) + one NLB IPv4
  3.65, that is +21.54 (eu-north-1) or +23.80 (eu-central-1). One Availability Zone assumed.

| Size | Arch | eu-north-1: compute / changing / stable | eu-central-1: compute / changing / stable |
|---|---|---|---|
| 0.5 vCPU, 2 GB | x86 | 23.40 / 33.55 / **55.09** | 24.46 / 35.80 / **59.60** |
| 0.5 vCPU, 2 GB | arm64 | 18.72 / 28.87 / **50.41** | 19.57 / 30.92 / **54.72** |
| 1 vCPU, 4 GB | x86 | 46.79 / 56.94 / **78.49** | 48.91 / 60.26 / **84.06** |
| 1 vCPU, 4 GB | arm64 | 37.43 / 47.58 / **69.13** | 39.14 / 50.49 / **74.28** |
| 2 vCPU, 8 GB | x86 | 93.59 / 103.74 / **125.28** | 97.82 / 109.17 / **132.97** |
| 2 vCPU, 8 GB | arm64 | 74.87 / 85.02 / **106.56** | 78.27 / 89.62 / **113.42** |

One-year Compute Savings Plan (stable total): eu-north-1 x86 51.58 / 71.47 / 111.24, arm64 46.44 / 61.18 / 90.68;
eu-central-1 x86 55.93 / 76.72 / 118.30, arm64 50.55 / 65.96 / 96.77 (for 2 / 4 / 8 GB).

EFS backup cost is not included (not priced).

## 6. Managed database fit

- RDS for MariaDB supports 10.11, 11.4, 11.8 and 12.3 (10.6 ending); 11.7 is not listed, so the version in the local
  compose file would have to move to a listed one. Whether Supla accepts that is open (`stack`).
  https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/MariaDB.Concepts.VersionMgmt.html Confidence: high.
- TimescaleDB: not in the RDS for PostgreSQL extension tables for versions 15-19
  (https://docs.aws.amazon.com/AmazonRDS/latest/PostgreSQLReleaseNotes/postgresql-extensions.html, first 100 000
  characters; the rest covers older versions). So a TimescaleDB database would stay self-run. Confidence: medium-high.
- Added cost per month, Single-AZ MariaDB with 20 GB gp3, on demand, backups beyond the free allowance not counted:

| Class | eu-north-1 | eu-central-1 |
|---|---|---|
| db.t4g.micro | 0.016 x 730 + 20 x 0.12 = 11.68 + 2.40 = **14.08** | 0.019 x 730 + 20 x 0.137 = 13.87 + 2.74 = **16.61** |
| db.t4g.small | 24.09 + 2.40 = **26.49** | 27.01 + 2.74 = **29.75** |

- Trade-off (inferred): RDS takes over database backup and patching, but does not hold the certificates, volumes or a
  TimescaleDB database, so the host still needs its own backup. Lightsail managed databases were not studied.

## 7. Backup features and prices

- EBS snapshots: price above; 20 GB assumed. Automating them (Data Lifecycle Manager) was not studied.
- Lightsail: daily automatic snapshots, the latest seven kept, deleted with the source instance; manual ones stay.
  https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-configuring-automatic-snapshots.html
  $0.05 per GB-month. Confidence: high. How much seven snapshots of one instance bill as was not verified.
- Snapshots of a running database host are crash-consistent only (inferred; dump procedures belong to `operation`).

## 8. Free Tier, trials and credits

Do not assume the account qualifies.

- New accounts: $100 credit at sign-up, up to $100 more for activities; the free plan ends after 6 months or when the
  credits run out, then the account closes unless upgraded (inferred from "account closes").
  https://aws.amazon.com/free/ and https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-free-tier-usage.html
  Confidence: high for amounts and period. Free-plan access is limited to selected services.
- `t4g.small` trial: 750 hours a month until 2027-12-31 for all existing and new customers, one per organisation;
  surplus CPU credits are billed. https://aws.amazon.com/ec2/faqs/ and https://aws.amazon.com/ec2/instance-types/t4/
  Confidence: high. If it applies, and disk, snapshots and IPv4 stay billed (inferred), a 2 GB arm64 host costs about
  $7.61 (eu-north-1) or $8.09 (eu-central-1) a month until then.
- Lightsail: the pages say a free start exists under the Free Tier but give no terms. Gap.
- Terms for accounts created before 2025-07-15 were not on the page read. Gap.

## 9. Domain and DNS

Route 53 registration or renewal per year: `.com` $16, `.net` $17, `.org` $16, `.eu` $8, `.de` $9, `.link` $5,
`.click` $3; `.pl` does not appear in the list. Credits cannot pay domain fees.
https://d32ze2gidvkk54.cloudfront.net/Amazon_Route_53_Domain_Registration_Pricing_20140731.pdf (PDF created
2026-11-12). Confidence: medium-high. An outside registrar and outside DNS are possible (inferred); not priced.

## 10. Earlier AWS task

`docs/sdd/research/2026-11-12-ci-aws-runner/` holds `planning/research-brief.md` and a state file only: no findings on
limits or prices. It gives the region choice, eu-north-1 (`planning/research-brief.md:43`).
It answers nothing for this research. Confidence: high.

## 11. Trade-offs, in facts

- Lightsail: lowest on-demand totals at 2, 4 and 8 GB, fixed bill, IPv4, disk and transfer included; fixed bundle
  sizes, architecture not confirmed, fewer controls than EC2 (inferred).
- EC2: arm64 and x86, commitment discounts, disk sized freely, Elastic IP; more parts billed, unlimited CPU mode can
  add cost, more to configure (inferred).
- ECS on EC2: EC2 price plus task definitions and an agent to learn; the host is still patched by the operator
  (inferred).
- Fargate: no host to patch; needs a load balancer for a stable address and EFS for data; highest totals.
- All single-host options: one Availability Zone, an outage or update stops the whole home automation cloud
  (inferred).

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
|---|---|---|---|---|
| 1 | Windows bundles, Windows CPU credit prices | price files | Stack is Linux | A Windows host is considered |
| 2 | Lightsail compute- and memory-optimised and IPv6-only bundles (4 GB IPv6-only $20) | Lightsail pricing page | IPv6-only cannot be assumed for home devices (inferred); others above need | Devices and clients are confirmed to use IPv6 |
| 3 | Lightsail snapshot answer about export to EC2 | WebFetch of a page that had no content | Model's own memory, not the page | Export is checked on a readable page |
| 4 | Multi-AZ prices, Aurora, three-year and upfront terms | price files | Beyond one household's first step | Higher availability or long commitment is wanted |
| 5 | NAT gateway for private subnets | ECS networking pages | Public subnet assumed | A private subnet design is chosen |
| 6 | Spot instances | not read | Interruptions do not suit an always-on server (inferred) | Short test environments are wanted |

## Gaps

1. Lightsail processor architecture, free-trial terms, DNS zones and managed database fit: not confirmed.
2. Memory and CPU need of the stack is unknown here (`stack`); no size is judged sufficient.
3. Unix socket between two containers on Fargate, and a database on EFS: untested (spike candidates).
4. Not priced: AWS Backup for EFS, CloudWatch logs and alarms, ECR, SES or other mail, Secrets Manager, ECS Managed
   Instances, EKS worker nodes, three-year terms, RDS backup overage, tax.
5. Snapshot volume (20 GB), disk (30 GB) and LCU use are assumptions.
6. Elastic Beanstalk and Outposts or Local Zones were not studied.

## Open questions for the design

- Is arm64 usable with the released images? It decides `t4g` and Fargate ARM.
- Must the address survive replacing the host (Elastic or static IP and a DNS name are enough on one instance)?
- Is a fixed bill preferred over finer control and commitment discounts?
- Database on the host or managed, given the MariaDB version list and TimescaleDB?
- Does the account qualify for credits or the `t4g.small` trial? (Not to be checked by research.)
