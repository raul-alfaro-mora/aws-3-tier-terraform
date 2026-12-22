# 3-tier internal portal on AWS with Terraform

> 🚧 **Work in progress.** Phase 2 of 6 (test server) is done. See the [roadmap](#roadmap).

I'm learning Terraform, and this is my first real project with it. I write the code myself, with an AI assistant reviewing it and fixing my mistakes along the way. The design decisions are mine, and I explain each one in [docs/decisions.md](docs/decisions.md).

## The scenario

This is a made-up scenario: a retail chain with 35 sports shops in Spain and about 140 employees. Every shop uses an internal web portal to check stock, order from the warehouse, process returns and issue invoices.

Today that portal runs on **a single VPS**, with the app and the database on the same machine:

- When the server restarts or hangs, **all 35 shops are blocked at once**. During the last January sales they couldn't check stock for 2 hours.
- On Saturdays and during sales the portal gets very slow.
- The database port is open to the internet.
- Nobody knows how the server was set up, and there is no documentation.

**The job:** migrate the portal to AWS so that it survives the failure of a server or a whole data center, handles the peaks, keeps the database private, and can be rebuilt from code.

### Requirements

| Id | Requirement |
|---|---|
| R1 | The portal stays up if a server fails, or even a whole data center (Availability Zone). |
| R2 | It handles weekend and sales peaks without paying for oversized machines all month. |
| R3 | The database is not reachable from the internet. Each layer only talks to the layer it needs. |
| R4 | The whole infrastructure can be rebuilt from scratch and is documented. Nothing is done by hand. |
| R5 | The cost is known, predictable and within budget. |
| R6 | No passwords or credentials in the code. |

### Business numbers

| | |
|---|---|
| Budget | Max €400/month (up to €600 in sales months) |
| Current cost | €80/month for one large VPS |
| Normal load | 60–80 employees connected at the same time |
| Peaks | 5–8× more concurrent requests (Saturdays, sales, Christmas) |
| RTO / RPO | 15 minutes / 15 minutes |
| Opening hours | 9:30 to 22:00, Monday to Saturday |

The shops connect over their normal internet line (no corporate VPN), and managers also connect from their phones or laptops when they're out of the shop.

## Architecture

So far (phase 2):

- 1 VPC (`10.0.0.0/16`) in `eu-south-2` (Spain), across 2 Availability Zones.
- 6 subnets, one of each type per AZ:

| Layer | eu-south-2b | eu-south-2c | Internet access |
|---|---|---|---|
| Public (entry point) | `10.0.1.0/24` | `10.0.2.0/24` | In and out through the Internet Gateway |
| Private (application) | `10.0.10.0/24` | `10.0.20.0/24` | Out only, through the NAT Gateway in its own AZ |
| Private (data) | `10.0.100.0/24` | `10.0.200.0/24` | None |

- 1 Internet Gateway, 2 NAT Gateways (one per AZ) and one route table per AZ for the private subnets.

- 1 test server (phase 2 only): a `t4g.micro` (ARM) with Amazon Linux 2023 in a public subnet. A startup script installs nginx and shows which instance and AZ served the page.
  - Security group: only HTTP (port 80) in. No SSH, no port 22.
  - Shell access through AWS Systems Manager Session Manager, using an IAM role. No SSH keys.
  - In phase 3 it is replaced by servers in the private subnets behind a load balancer.

Diagram: coming in phase 6.

## How to deploy

Requirements: an AWS account, AWS CLI with a profile that isn't root, and Terraform ≥ 1.5.

Copy the example variables file and change the values if you want (region, AZs, IP ranges):

```bash
cp terraform.tfvars.example terraform.tfvars
```

Then:

```bash
terraform init
terraform plan
terraform apply
```

⚠️ **NAT Gateways are billed by the hour.** Destroy everything when you're done:

```bash
terraform destroy
```

## Roadmap

- [x] 0. Setup: repo, `.gitignore`, AWS credentials, budget alert
- [x] 1. Network: VPC, subnets, Internet Gateway, NAT, route tables
- [x] 2. Test server that shows which instance and AZ is serving the page
- [ ] 3. Application layer: servers that scale and replace themselves, behind a single entry point
- [ ] 4. Data layer, secrets and the app
- [ ] 5. Modules and remote state
- [ ] 6. Diagram, failure test, cost table

## Cost

Full table coming in phase 6. For now, the fixed cost of the network is the 2 NAT Gateways, about $70/month if they run 24/7. In development, everything is destroyed after each session.

## License

MIT
