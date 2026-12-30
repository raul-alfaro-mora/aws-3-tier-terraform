# 3-tier internal portal on AWS with Terraform

A WordPress portal running on AWS across two data centers: it replaces its own servers, keeps the database private, and is built and destroyed with Terraform.

I'm learning Terraform, and this is my first real project with it. I write the Terraform myself, with an AI assistant that explains, gives me hints and reviews it. The startup script that installs WordPress was written by the AI. The design decisions are mine, and I explain each one in [docs/decisions.md](docs/decisions.md).

<!-- TODO 30 Dec: diagram -->
![Architecture](images/architecture.png)

## The scenario

This is a made-up scenario: a retail chain with 35 sports shops in Spain and about 140 employees. Every shop uses an internal web portal to check stock, order from the warehouse, process returns and issue invoices.

Today that portal runs on **a single VPS**, with the app and the database on the same machine:

- When the server restarts or hangs, **all 35 shops are blocked at once**. During the last January sales they couldn't check stock for 2 hours.
- On Saturdays and during sales the portal gets very slow.
- The database port is open to the internet.
- Nobody knows how the server was set up, and there is no documentation.

**The job:** move the portal to AWS so that it survives the failure of a server or a whole data center, handles the peaks, keeps the database private, and can be rebuilt from code.

WordPress stands in for the real portal. The project is about the infrastructure, not the app.

### Requirements

| Id | Requirement | How it's covered |
|---|---|---|
| R1 | The portal stays up if a server fails, or even a whole data center (Availability Zone). | At least 2 servers in 2 AZs, Multi-AZ database |
| R2 | It handles weekend and sales peaks without paying for oversized machines all month. | Auto Scaling, from 2 to 4 servers |
| R3 | The database is not reachable from the internet. Each layer only talks to the layer it needs. | Private subnets and one security group per layer |
| R4 | The whole infrastructure can be rebuilt from scratch and is documented. | Terraform, this README and the decisions file |
| R5 | The cost is known, predictable and within budget. | [Cost table](#cost) |
| R6 | No passwords or credentials in the code. | Secrets Manager and IAM roles |

### Business numbers

| | |
|---|---|
| Budget | Max €400/month (up to €600 in sales months) |
| Current cost | €80/month for one large VPS |
| Normal load | 60–80 employees connected at the same time |
| Peaks | 5–8× more concurrent requests (Saturdays, sales, Christmas) |
| RTO / RPO | 15 minutes / 15 minutes |
| Opening hours | 9:30 to 22:00, Monday to Saturday |

## Architecture

Everything runs in one VPC (`10.0.0.0/16`) in `eu-south-2` (Spain), across 2 Availability Zones.

| Layer | What's in it | eu-south-2b | eu-south-2c | Internet access |
|---|---|---|---|---|
| Public | Load balancer, 2 NAT Gateways | `10.0.1.0/24` | `10.0.2.0/24` | In and out |
| Application | WordPress servers, shared disk (EFS) | `10.0.10.0/24` | `10.0.20.0/24` | Out only, through the NAT in its own AZ |
| Data | MySQL database (RDS) | `10.0.100.0/24` | `10.0.200.0/24` | None |

What happens when someone opens the portal:

1. DNS (Route 53) points the portal's address to the **load balancer**, the only entry point from the internet. It uses HTTPS, and plain HTTP is redirected.
2. The load balancer sends it to one of the healthy **servers**: `t4g.micro` (ARM), Amazon Linux 2023, nginx and PHP.
3. The server reads texts and users from the **database** (RDS for MySQL, with a standby copy in the other AZ).
4. Photos, themes and plugins come from a **shared disk** (EFS), so every server sees the same files.

Each security group only accepts traffic from the layer in front of it:

| Security group | Accepts | From |
|---|---|---|
| Load balancer | 443, and 80 only to redirect | Internet |
| Servers | 80 | Load balancer |
| Database | 3306 | Servers |
| Shared disk | 2049 | Servers |

There is no SSH and no port 22. Shell access goes through Session Manager.

### Backups

| What | In Spain | In Ireland |
|---|---|---|
| Database | Automated backups, 30 days | Copied automatically, 30 days |
| Photos, themes and plugins | Daily, 30 days | Daily copy, 30 days |

If all of Spain went down, the data would still be in Ireland. Bringing the portal back there would take hours, not minutes ([decision 5](docs/decisions.md)).

## Tests

| Test | Result | Client's limit |
|---|---|---|
| Force a database failover to the other AZ | Back in 15–20 seconds, twice, with nothing done by hand | 15 minutes |
| Upload one photo and request it 10 times | 10 of 10 OK, served by both servers | – |
| Terminate a web server | TODO 30 Dec | 15 minutes |
| Load test: does it add servers? | TODO 30 Dec | – |

The database failover, one request every 3 seconds:

![Database failover test](images/database-failover-test.png)

The same photo served by two different servers:

![Shared storage test](images/shared-storage-test.png)

These are forced tests with almost no traffic, so a real failure could take a bit longer.

## How to deploy

You need:

- An AWS account and an AWS CLI profile that isn't root.
- Terraform 1.11 or newer.
- A domain where you can add DNS records.
- The `eu-south-2` region enabled in your account. It's off by default. If you use another region, change it in `terraform.tfvars` (`aws_region` and `azs`), `terraform/backend.tf` and `bootstrap/main.tf`.

⚠️ **This costs about $0.20 per hour while it's running.** Destroy it when you're done.

**1. Create the state bucket and the DNS zone** (only once). Choose a subdomain for the portal, for example `portal.example.com`:

```bash
cd bootstrap
echo 'portal_domain = "portal.example.com"' > terraform.tfvars
terraform init
terraform apply
```

It prints the bucket name and four name servers. In the DNS of your domain, add four `NS` records for the subdomain, one per name server.

**2. Fill in your settings:**

```bash
cd ../terraform
cp backend.hcl.example backend.hcl
cp terraform.tfvars.example terraform.tfvars
```

Write your bucket name in `backend.hcl` and your subdomain in `terraform.tfvars`. The other values work as they are.

**3. Deploy:**

```bash
terraform init -backend-config=backend.hcl
terraform apply
```

It takes around 15 minutes, mostly because of the database. If it's the first Auto Scaling group in your account, it can fail while AWS creates a role. Run `terraform apply` again.

**4. Finish the WordPress setup.** Open `https://` and your subdomain, and create the admin user right away: until you do, anyone with the address could do it.

**5. Destroy everything:**

```bash
terraform destroy
```

This also deletes the database and the photos, with no final backup. It's set up that way for a demo. Two things stay: the state bucket and the DNS zone ($0.50/month). The database backups already copied to Ireland also stay until they expire, so delete them by hand in RDS → Automated backups → Replicated.

## Cost

Running 24/7 for a month (730 hours), on-demand prices for `eu-south-2`, December 2026, without taxes:

| | $/month |
|---|---|
| 2 NAT Gateways | 70.08 |
| Database: RDS `db.t4g.micro` Multi-AZ + 20 GB | 30.63 |
| Load balancer, with 1 LCU on average | 24.24 |
| 4 public IPv4 addresses | 14.60 |
| 2 servers `t4g.micro` + disks | 14.84 |
| Shared disk (EFS), 5 GB | 1.65 |
| DNS zone | 0.50 |
| Encryption key in Ireland | 1.00 |
| Database password in Secrets Manager | 0.84 |
| **Total** | **about 158** |

The domain, the backup storage and the data transfer are not included, because they depend on the domain and the amount of data. Each extra server during a peak adds about $0.01 per hour.

That's well under the €400 budget, but twice what the VPS costs today. The biggest line is the NAT Gateways, and I explain why I kept two in [decision 4](docs/decisions.md).

## Known limits

- **I haven't tested a full recovery in Ireland.** The backups are copied there, but I haven't rebuilt the portal from them.
- **The load balancer talks to the servers over HTTP**, inside the private network. HTTPS ends at the load balancer.
- **There is no alerting.** If something fails, nobody gets a message.
- **WordPress is not updated from its admin panel.** That would only change one server. New versions arrive when the servers are replaced.

## Roadmap

- [x] Network, load balancer, Auto Scaling, database, shared disk and secrets
- [x] Terraform state in S3 with locking
- [x] HTTPS with my own domain
- [x] Backups of the database and the shared disk, with a copy in Ireland
- [ ] Test a full recovery in Ireland
- [ ] Alerts when something fails
- [ ] Change the database password on Sunday night, and measure the errors while it changes
- [ ] Add servers before the known peaks, not only when the CPU goes up
- [ ] Split the code into reusable modules

## License

MIT
