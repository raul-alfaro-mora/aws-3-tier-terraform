# How to deploy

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

Write your bucket name in `backend.hcl`, and your subdomain and the email for the alerts in `terraform.tfvars`. The other values work as they are.

**3. Deploy:**

```bash
terraform init -backend-config=backend.hcl
terraform apply
```

It takes around 15 minutes, mostly because of the database. If it's the first Auto Scaling group in your account, it can fail while AWS creates a role. Run `terraform apply` again.

**4. Finish the WordPress setup.** Open `https://` and your subdomain, and create the admin user right away: until you do, anyone with the address could do it.

AWS also sends you an email to confirm the alerts. Click **Confirm subscription**, or you won't get any.

**5. Destroy everything:**

```bash
terraform destroy
```

This also deletes the database and the photos, with no final backup. It's set up that way for a demo. Two things stay: the state bucket and the DNS zone ($0.50/month). The database backups already copied to Ireland also stay until they expire, so delete them by hand in RDS → Automated backups → Replicated.
