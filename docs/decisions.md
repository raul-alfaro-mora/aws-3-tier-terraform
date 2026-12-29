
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
- The files are not backed up yet. It's in the roadmap.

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
