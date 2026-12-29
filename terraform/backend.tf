# The bucket name is passed at init time: see backend.hcl.example
terraform {
  backend "s3" {
    key          = "portal/terraform.tfstate"    
    region       = "eu-south-2"
    encrypt      = true
    use_lockfile = true
  }
}