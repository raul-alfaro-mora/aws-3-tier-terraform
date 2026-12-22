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

**Status:** Accepted (to be built in phase 4)
**Requirement:** R1, R4, R5

**Context:** R1 covers the loss of one AZ, not of the whole Spanish region. The data (stock, orders, invoices) is the only part that can't be rebuilt. The servers can be recreated with Terraform.

**Options considered:**
- Multi-region: a second copy of everything running in Ireland
- No protection against a regional outage
- Backup & Restore: copy the database backups to Ireland automatically

**Decision:** Backup & Restore. RDS cross-region automated backups to `eu-west-1`.

**Why:** A second running copy would roughly double the bill. Copying backups only costs storage, and if Spain goes down I can run the same Terraform in Ireland and restore the database there (R4).

**Trade-off:** Recovering from a full regional outage takes hours, not minutes. That's above the 15-minute RTO, which I accept for a very unlikely event.
## 6. Operating system: Amazon Linux 2023

**Status:** Proposed
**Requirement:** R5

**Context:**

**Options considered:**
- Amazon Linux 2023
- Ubuntu
- Red Hat Enterprise Linux

**Decision:**

**Why:**

**Trade-off:**

## 7. Instance architecture: ARM (Graviton) vs x86

**Status:** Proposed
**Requirement:** R5

**Context:**

**Options considered:**
- x86 (t3)
- ARM / Graviton (t4g)

**Decision:**

**Why:**

**Trade-off:**

## 8. Server access: Session Manager vs SSH

**Status:** Proposed
**Requirement:** R3

**Context:**

**Options considered:**
- SSH (port 22) restricted to my IP
- AWS Systems Manager Session Manager (no inbound ports)

**Decision:**

**Why:**

**Trade-off:**