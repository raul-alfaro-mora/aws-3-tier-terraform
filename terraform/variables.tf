variable "aws_region" {
  description = "AWS region where everything is deployed"
  type        = string
  default     = "eu-south-2"
}

variable "project_name" {
  description = "Prefix for resource names and value of the Project tag"
  type        = string
  default     = "3-tier"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "azs" {
  description = "Availability Zones to use, one per subnet pair (index 0 and 1)"
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for the public subnets (entry point and NAT), one per AZ"
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for the private application subnets, one per AZ"
  type        = list(string)
}

variable "data_subnet_cidrs" {
  description = "CIDR blocks for the private data subnets, one per AZ"
  type        = list(string)
}
