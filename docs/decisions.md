# Design decisions

Each entry records a choice between at least two reasonable options, and the requirement (R1–R6 in the [README](../README.md)) it serves.

## 1. Region: eu-south-2 (Spain)

**Status:** Accepted
**Requirement:** R5, latency

**Context:** All 35 shops and their staff are in Spain. Everything runs in one AWS region.

**Options considered:**
- eu-south-2, Spain (closest to the shops, data stays in Spain)
- eu-west-1, Ireland (slightly cheaper, more services)

**Decision:** eu-south-2.

**Why:** Lower latency for stock checks and invoicing, and the company's data stays in Spain.

**Trade-off:** Prices are a bit higher than in Ireland.

## 2. Two Availability Zones instead of three

**Status:** Accepted
**Requirement:** R1 vs R5

**Context:** R1 asks the portal to survive the loss of a whole data center (one AZ). eu-south-2 has three AZs.

**Options considered:**
- 2 AZs, 6 subnets
- 3 AZs, 9 subnets

**Decision:** 2 AZs (`eu-south-2b` and `eu-south-2c`), with 6 `/24` subnets in one VPC (`10.0.0.0/16`).

**Why:** Subnets are free, but every AZ I use needs its own running servers and its own NAT Gateway. With 3 AZs the minimum cost goes up by about 50%, and 60–80 concurrent users don't need it. A standard Multi-AZ RDS only uses 2 AZs anyway.

**Trade-off:** If one AZ fails, I lose 50% of the capacity (not 33%) until Auto Scaling replaces it.

## 3. Application and data in private subnets

**Status:** Accepted
**Requirement:** R3

**Context:** The application servers need to be reachable by the load balancer and to download updates. The database only needs to be reachable by the application.

**Options considered:**
- Application servers in public subnets with a public IP, protected only by security groups (no NAT cost)
- Application and data in private subnets with no public IPs

**Decision:** 2 public subnets (entry point and NAT), 2 private subnets for the application and 2 private subnets for the data. Data subnets have no route to the internet at all.

**Why:** Defense in depth. With a public IP, a single mistake in a security group rule would expose a server to the internet. In a private subnet the server can't be reached from outside even if a rule is wrong.

**Trade-off:** The private servers need a NAT to go out to the internet, and NAT costs money (decision 4).

## 4. Two NAT Gateways, one per AZ

**Status:** Accepted
**Requirement:** R1 vs R5

**Context:** The application servers live in private subnets but need outbound internet access (packages, updates). A managed NAT Gateway costs about $35/month each, just for existing.

**Options considered:**
- 1 NAT Gateway shared by both AZs (~$35/month), but it becomes a single point of failure for outbound traffic
- NAT instance on a tiny EC2 (`fck-nat`, ~$3/month), but it's one more server to patch and monitor
- 2 NAT Gateways, one per AZ (~$70/month)

**Decision:** 2 NAT Gateways, each private subnet routes through the NAT in its own AZ.

**Why:** With a €400/month budget I can pay for real high availability with zero maintenance. With only one NAT, if its AZ fails, the servers in the other AZ keep serving users but can't download anything, and new servers launched by Auto Scaling might fail to install the app. The client has no cloud team to maintain a NAT instance.

**Trade-off:** About $35/month more than a single NAT. For a small project with a tight budget, I would pick one NAT or `fck-nat`.

## 5. Disaster recovery: backup and restore to Ireland

**Status:** Accepted
**Requirement:** R1, R4, R5

**Context:** R1 covers the loss of one AZ, not of the whole Spanish region. The data (stock, orders, invoices) is the only part that can't be rebuilt. The servers can be recreated with Terraform.

**Options considered:**
- Multi-region: a second copy of everything running in Ireland
- No protection against a regional outage
- Backup & Restore: copy the database backups to Ireland automatically

**Decision:** Backup & Restore. RDS cross-region automated backups to `eu-west-1`, plus a daily copy of the shared disk (decision 16).

**Why:** A second running copy would roughly double the bill. Copying backups only costs storage, and if Spain goes down I can run the same Terraform in Ireland and restore the database there (R4).

**Trade-off:** Recovering from a full regional outage takes hours, not minutes. That's above the 15-minute RTO, which I accept for a very unlikely event.

## 6. Operating system: Amazon Linux 2023

**Status:** Accepted
**Requirement:** R5 (cost), R6 (no secrets / secure access)

**Context:**
The web servers need a Linux OS. It has to be cheap, get security updates and work well with the AWS services this project uses (Session Manager, Graviton instances).

**Options considered:**
- Amazon Linux 2023
- Ubuntu Server LTS
- Red Hat Enterprise Linux (RHEL)

**Decision:**
Amazon Linux 2023 for all web servers.

**Why:**
- No license cost. RHEL would add a license fee per instance, and the budget is tight.
- Built and maintained by AWS: security updates are free, and AWS Support covers it if needed.
- The SSM Agent comes preinstalled, so Session Manager (decision 8) works without extra setup.
- There is an ARM (Graviton) version, needed for decision 7.
- The latest AMI ID is published as a public SSM parameter, so Terraform always gets the current version without hard-coding an AMI ID.

Ubuntu would also work and has more community guides, but AL2023 needs less setup on AWS.

**Trade-off:**
- Support ends on 30 June 2029. Before that date the servers must move to the next Amazon Linux version.
- Fewer guides and community answers than Ubuntu.
- Made for AWS. It can run elsewhere as a virtual machine, but if the company left AWS I would probably change the OS too.

## 7. Instance architecture: ARM (Graviton) vs x86

**Status:** Accepted
**Requirement:** R5 (cost)

**Context:**
EC2 offers two CPU architectures: x86 (Intel/AMD) and ARM (AWS Graviton). The web servers run nginx and a ready-made PHP app on Amazon Linux 2023, and all of it is available for both architectures.

**Options considered:**
- x86 (t3)
- ARM / Graviton (t4g)

**Decision:**
ARM (Graviton) instances, starting with t4g.micro.

**Why:**
- Everything the servers run (OS, nginx, the app, the SSM Agent) works on ARM, so there is no technical reason to stay on x86.
- t4g is about 20% cheaper per hour than the same size of t3, with similar performance. AWS designs Graviton chips itself, and that saving shows in the price.
- Lower cost per server helps stay within the budget, especially during sales peaks when the Auto Scaling group adds more instances.

**Trade-off:**
- Some software is only built for x86. If the company needs one of those tools in the future, it would not run on these servers.
- Moving back to x86 would be simple: in Terraform it means changing the instance type (t4g → t3) and the AMI parameter (arm64 → x86_64). The user data is a plain Bash script and works the same on both. So this decision is easy to undo.

## 8. Server access: Session Manager vs SSH

**Status:** Accepted
**Requirement:** R6 (no secrets in code), R3 (servers not exposed)

**Context:**
Admins need shell access to the web servers to check logs and fix problems. In phase 3 the servers move to private subnets with no public IP.

**Options considered:**
- SSH with a key pair (port 22 open)
- SSH through a bastion host in a public subnet
- AWS Systems Manager Session Manager

**Decision:**
Session Manager for all shell access. No SSH keys and no port 22.

**Why:**
- No inbound port needed: the SSM Agent on the server connects out to AWS, so the security group only allows web traffic.
- No SSH keys to create, share, rotate or lose. Access is controlled with IAM permissions, the same way as the rest of AWS.
- Works in private subnets without a bastion host, which saves an extra server and its cost.
- Each session start is recorded in CloudTrail (who and when). Session output can also be sent to CloudWatch Logs or S3 if needed.
- Can be used from the AWS console or from the terminal (`aws ssm start-session`).

**Trade-off:**
- Each instance needs an IAM role with the AmazonSSMManagedInstanceCore policy, attached through an instance profile. I learned this the hard way: the role existed, but the connection failed until the instance profile was attached to the instance.
- The servers need outbound access to the SSM endpoints (through the NAT Gateway now, or VPC endpoints later).
- Copying files is less direct than with `scp`.

## 9. Application layer: load balancer and Auto Scaling vs one bigger server

**Status:** Accepted
**Requirement:** R1, R2, R5

**Context:** Today the portal runs on one VPS. When it fails, all the shops stop, and it gets slow on Saturdays and during sales.

**Options considered:**
- One bigger server
- Several servers behind a load balancer, added by hand when needed
- An Application Load Balancer with an Auto Scaling group

**Decision:** Application Load Balancer + Auto Scaling group, with the servers in the private subnets of both AZs.

**Why:**
- I pay for the capacity the load needs at each moment. A bigger server means paying all month for power that is only used in the peaks.
- Making a single server bigger means stopping it, probably right in the middle of a peak. Adding servers by hand is slow and someone has to be there.
- If a server fails, the load balancer stops sending users to it and the group replaces it without anyone doing anything.

**Trade-off:**
- The load balancer has a fixed cost, even with no traffic.
- Servers can disappear at any time, so nothing important can live only on their disk (decision 12).
- The health check page doesn't test the database on purpose. If it did, a database failover would make the group replace servers that are fine.

## 10. Number of servers: 2 minimum, 4 maximum

**Status:** Accepted for testing, to be reviewed with real usage data
**Requirement:** R1, R2, R5

**Context:** The group needs a minimum, a maximum and a rule to scale. This is a made-up company, so there is no real data on how much CPU the portal uses.

**Options considered:**
- Minimum 1: cheaper, but if that server fails the portal is down until a new one is ready
- Minimum 2, maximum 4
- A higher maximum, sized for the 5–8× peaks

**Decision:** Minimum 2 (one per AZ), maximum 4 (two per AZ), scaling to keep the average CPU around 50%.

**Why:** With two servers there is always one in each AZ, so losing a server or a whole AZ doesn't stop the portal. Four is enough to test that scaling works without spending more than needed.

**Trade-off:** Four `t4g.micro` may not be enough for a real sales peak. With a real client I would measure the current server first and then set the size and the maximum.

## 11. Database: RDS Multi-AZ vs Aurora vs MySQL on EC2

**Status:** Accepted
**Requirement:** R1, R3, R5

**Context:** WordPress needs a MySQL-compatible database. It has to survive the loss of an AZ, and the client has no team to look after it.

**Options considered:**
- MySQL installed on EC2
- RDS for MySQL, Multi-AZ (about $31/month with a `db.t4g.micro` and 20 GB)
- Aurora MySQL with two instances (about $115/month with `db.t4g.medium`, storage not included)

**Decision:** RDS for MySQL 8.4, Multi-AZ, in the data subnets.

**Why:**
- AWS manages the backups, the patches and the standby copy. On EC2 all of that would be my job.
- Aurora is more powerful, but 60–80 users don't need it and it costs almost four times more.
- I forced a failover twice and the portal was back in 15–20 seconds. The client's limit is 15 minutes.

**Trade-off:**
- The standby costs the same as the main database and can't serve reads.
- Multi-AZ is not a backup: if someone deletes a table, it's deleted in both copies. That's why there are also 30 days of automated backups.

## 12. Uploaded files: shared disk (EFS)

**Status:** Accepted
**Requirement:** R1, R2

**Context:** WordPress keeps its texts, users and settings in the database, but photos, themes and plugins are files on disk. With several servers, a photo uploaded to one of them would not exist on the others.

**Options considered:**
- The disk of each server (EBS): not shared, and lost when the server is replaced
- S3 with a WordPress plugin: cheaper storage, but it depends on a third-party plugin
- EFS: a disk that all the servers mount at the same time

**Decision:** EFS mounted on `wp-content`, encrypted, with one mount target per AZ. The WordPress code itself is installed on each server at boot.

**Why:** WordPress works as if it were a normal folder, with no plugins or code changes. I uploaded one photo and both servers returned it, 10 out of 10 requests.

**Trade-off:**
- EFS costs more per GB than S3 and is slower with many small files.
- EFS has no backups by default, so I added them with AWS Backup (decision 16).

## 13. Terraform state: S3 with locking, created in a separate folder

**Status:** Accepted
**Requirement:** R4

**Context:** Terraform writes down everything it creates in a state file. It was only on my development machine. If I lost it, `terraform destroy` wouldn't know what to delete.

**Options considered:**
- Local file
- Local file with a copy in S3 every now and then: the copy can be out of date
- S3 as the Terraform backend

**Decision:** S3 backend with `use_lockfile`. The bucket is created once from the `bootstrap/` folder, with versioning, encryption and public access blocked.

**Why:**
- Terraform reads and writes the state directly in S3, so there is always one up-to-date copy.
- The lock stops two people from running `apply` at the same time.
- The bucket has to exist before Terraform can use it, and it has to survive `terraform destroy`. That's why it lives in its own folder with its own state.

**Trade-off:**
- One extra step the first time.
- The state of `bootstrap/` stays local. It only describes one bucket, so if I lost it I could import it again.

## 14. Database password: Secrets Manager, read again every minute

**Status:** Accepted
**Requirement:** R6

**Context:** RDS creates the password, keeps it in Secrets Manager and changes it every 7 days. At first the servers only read it when they booted, so the portal would have stopped working after the first change.

**Options considered:**
- Change the password less often: the same problem, only later
- Replace all the servers after every change
- Make the servers read the secret again every minute

**Decision:** A small script on each server, run every minute by a systemd timer, updates the local copy if the password has changed.

**Why:** The password is never in the code, and nobody has to do anything when it changes. The servers' IAM role can only read that one secret.

**Trade-off:**
- There can be up to a minute of errors after each change.
- Users have to log in again, because the WordPress session keys are derived from the password.
- The day of the change is not fixed yet. Moving it to Sunday night is in the roadmap.

## 15. HTTPS and DNS: Route 53 for the subdomain only

**Status:** Accepted
**Requirement:** R3, R4

**Context:** Employees log in to the portal over the internet, also from their phones, so passwords can't travel in plain text. A certificate needs a domain, and mine is registered in Cloudflare, where I also use it for other things.

**Options considered:**
- Keep all the DNS in Cloudflare and update it by hand: the load balancer gets a new address every time I rebuild
- Move the whole domain's DNS to Route 53
- Give Route 53 only the `portal` subdomain

**Decision:** The domain stays in Cloudflare, with four NS records that send `portal` to a Route 53 zone. The certificate is from ACM, validated by DNS, and port 80 only redirects to 443.

**Why:**
- Terraform creates the certificate, its validation and the address by itself. I only touched Cloudflare once.
- ACM certificates are free and renew automatically.
- The zone lives in `bootstrap/`. If I recreated it with everything else, AWS would give it new name servers and I'd have to change Cloudflare every time.

**Trade-off:**
- $0.50 a month for the zone, even when the portal is off.
- DNS is split between two providers, so you need to know where to look.
- HTTPS ends at the load balancer. From there to the servers it's HTTP, inside private subnets.

## 16. Backups of the shared disk: AWS Backup

**Status:** Accepted
**Requirement:** R1

**Context:** RDS makes its own backups, but EFS doesn't. If someone deleted the photos by mistake, they would be gone.

**Options considered:**
- No backups: EFS already keeps several copies in different AZs, but that doesn't help if a file is deleted
- EFS replication to Ireland: always up to date, but deletions are replicated too
- AWS Backup: a daily copy, kept for 30 days

**Decision:** AWS Backup, every night, with a second copy in Ireland. Both are kept for 30 days.

**Why:** It lets me go back to a day before the mistake, and it also covers losing the whole region.

**Trade-off:**
- `terraform destroy` also deletes the copies, because this is a demo I rebuild often. With a real client, the vaults would live in their own folder, so nobody could delete the backups together with the infrastructure.
- I can lose up to 24 hours of uploaded photos. The client asks for 15 minutes, so this doesn't meet the RPO for files, only for the database. I accept it because stock, orders and invoices are in the database.

## 17. Alerts: one CloudWatch alarm by email

**Status:** Accepted
**Requirement:** R1

**Context:** The portal replaces a failed server by itself, but nobody finds out. If it kept failing, the company would only notice when the portal was already down.

**Options considered:**
- No alerts, and check the console by hand
- An alarm for every service from the first day
- One alarm for the most important failure: losing a web server

**Decision:** One CloudWatch alarm that fires when there are fewer than 2 healthy servers for 2 minutes in a row, with an email through SNS.

**Why:**
- With one server left the portal still works, so there is time to act before the shops notice.
- It waits 2 minutes, so a single failed check doesn't send an email.
- If the data stops arriving, it counts as a failure too.
- It costs $0.10 a month.

**Trade-off:**
- An email can go unread at night. The shops open at 9:30, so I accept it.
- Nothing warns about the database or the backups yet. It's in the roadmap.
