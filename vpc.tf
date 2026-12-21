# ==========================================
# VPC
# ==========================================
resource "aws_vpc" "web" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# ==========================================
# SUBNETS (2 AZs)
# ==========================================

# --- Public layer (presentation) ---
resource "aws_subnet" "public_1" {
  vpc_id                  = aws_vpc.web.id
  cidr_block              = var.public_subnet_cidrs[0]
  availability_zone       = var.azs[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-public-1"
  }
}

resource "aws_subnet" "public_2" {
  vpc_id                  = aws_vpc.web.id
  cidr_block              = var.public_subnet_cidrs[1]
  availability_zone       = var.azs[1]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-public-2"
  }
}

# --- Private layer (application) ---
resource "aws_subnet" "private_1" {
  vpc_id            = aws_vpc.web.id
  cidr_block        = var.private_subnet_cidrs[0]
  availability_zone = var.azs[0]

  tags = {
    Name = "${var.project_name}-private-1"
  }
}

resource "aws_subnet" "private_2" {
  vpc_id            = aws_vpc.web.id
  cidr_block        = var.private_subnet_cidrs[1]
  availability_zone = var.azs[1]

  tags = {
    Name = "${var.project_name}-private-2"
  }
}

# --- Private layer (data) ---
# No route table association: they only use the VPC's local route (no internet at all)
resource "aws_subnet" "data_1" {
  vpc_id            = aws_vpc.web.id
  cidr_block        = var.data_subnet_cidrs[0]
  availability_zone = var.azs[0]

  tags = {
    Name = "${var.project_name}-data-1"
  }
}

resource "aws_subnet" "data_2" {
  vpc_id            = aws_vpc.web.id
  cidr_block        = var.data_subnet_cidrs[1]
  availability_zone = var.azs[1]

  tags = {
    Name = "${var.project_name}-data-2"
  }
}
