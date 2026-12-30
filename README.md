# 3-tier internal portal on AWS with Terraform

A WordPress portal running on AWS across two data centers: it replaces its own servers, keeps the database private, and is built and destroyed with Terraform.

I'm learning Terraform, and this is my first real project with it. I write the Terraform myself, with an AI assistant that explains, gives me hints and reviews it. The startup script that installs WordPress and the email alert were written by the AI, and it helped me write these docs. The design decisions are mine, and I explain each one in [docs/decisions.md](docs/decisions.md).

> **Status: first version working, now on pause.** I built it to practice for the AWS Solutions Architect Associate and HashiCorp Terraform Associate exams, with what I knew at the time. It isn't perfect: I know some of what is missing, and it's in the [roadmap](#roadmap). I'll come back to it as I keep learning.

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

### Alerts

If there are fewer than 2 healthy servers for 2 minutes, CloudWatch sends an email through SNS. Another email arrives when both are back ([decision 17](docs/decisions.md)).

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
| Terminate a web server | 2 failed requests in the first 15 seconds. The new server was ready in about 4 minutes, with nothing done by hand | 15 minutes |
| Open the portal with HTTPS | Works, with a valid certificate | – |

The database failover, one request every 3 seconds:

![Database failover test](images/database-failover-test.png)

A web server terminated. On the left, one request every 3 seconds: a `502`, a timeout, and then it works again. On the right, the state of the servers until both are healthy:

![Server failure test](images/server-failure-test.png)

The same photo served by two different servers:

![Shared storage test](images/shared-storage-test.png)

These are forced tests with almost no traffic, so a real failure could take a bit longer.

## Cost

Running 24/7 for a month (730 hours), on-demand prices for `eu-south-2`, December 2026, without taxes:

| | $/month |
|---|---|
| 2 NAT Gateways | 70.08 |
| Database: 2 × RDS `db.t4g.micro` (main + standby) + 20 GB on each | 30.63 |
| Load balancer, with 1 LCU on average | 24.24 |
| 4 public IPv4 addresses | 14.60 |
| 2 servers `t4g.micro` + disks | 14.84 |
| Shared disk (EFS), 5 GB | 1.65 |
| DNS zone | 0.50 |
| Encryption key in Ireland | 1.00 |
| Database password in Secrets Manager | 0.84 |
| 3 CloudWatch alarms | 0.30 |
| **Total** | **about 159** |

You can check it line by line in the [AWS Pricing Calculator](https://calculator.aws/#/estimate?id=a26aa2bd1db168745ef58f4dc1982752daaa4761). The calculator also shows one "Regional NAT Gateway" at $0, because the form doesn't accept zero. I don't use it.

The domain, the backup storage and the data transfer are not included, because they depend on the domain and the amount of data. Each extra server during a peak adds about $0.01 per hour.

### What a real company would pay

The table above uses the smallest servers, because this is a demo. They are enough to test the design, but they have much less power than the large VPS of the scenario. With bigger machines and everything else the same:

| Size | Web servers | Database (main + standby) | $/month |
|---|---|---|---|
| This demo | 2 × `t4g.micro` (1 GB) | 2 × `db.t4g.micro` (1 GB) | about 159 |
| Where I would start | 2 × `t4g.medium` (4 GB) | 2 × `db.t4g.medium` (4 GB) | [about 276](https://calculator.aws/#/estimate?id=5126a61e71948085894f53c654ad93e6981bcabe) |
| Close to a large VPS | 2 × `t4g.large` (8 GB) | 2 × `db.t4g.large` (8 GB) | about 432 |

I haven't tested the bigger sizes. I would start with the middle one, look at CPU and memory for a few weeks, and change the size with real data.

The normal budget is €400, about $428 (1 euro = $1.07, 18 December 2026). So the middle size fits, and the biggest one is right at the limit, before taxes.

On peak days Auto Scaling adds up to 2 servers. Running both of them 12 hours a day, 26 days a month, adds about $23 with `t4g.medium` or $46 with `t4g.large`. That stays inside the €600 for sales months.

So it costs several times more than the €80 VPS. What the company pays for is a portal that keeps working when a server or a data center fails. The biggest line in the demo is the NAT Gateways, and I explain why I kept two in [decision 4](docs/decisions.md).

## Known limits

- **The load balancer talks to the servers over HTTP**, inside the private network. HTTPS ends at the load balancer.
- **There is only one alert**, for lost servers. Nobody gets a message if the database runs out of space or a backup fails.
- **The login page is open to the internet**, with no limit on password attempts. HTTPS protects the traffic, but it doesn't stop someone from guessing passwords.
- **Uploaded files are copied once a day**, so up to 24 hours of photos can be lost ([decision 16](docs/decisions.md)).
- **WordPress is not updated from its admin panel.** That would only change one server. New versions arrive when the servers are replaced.

## Roadmap

- [x] Network, load balancer, Auto Scaling, database, shared disk and secrets
- [x] Terraform state in S3 with locking
- [x] HTTPS with my own domain
- [x] Backups of the database and the shared disk, with a copy in Ireland
- [x] Email alert when a server is lost
- [ ] Test a full recovery in Ireland
- [ ] Load test
- [ ] Protect the login page with AWS WAF, or allow only the shops' IPs
- [ ] Alerts for the database and the backups
- [ ] Change the database password on Sunday night, and measure the errors while it changes
- [ ] Add servers before the known peaks, not only when the CPU goes up
- [ ] Split the code into reusable modules

## Deploy it yourself

The steps are in [docs/deploy.md](docs/deploy.md). It takes around 15 minutes and costs about $0.20 per hour while it's running.

## License

MIT
