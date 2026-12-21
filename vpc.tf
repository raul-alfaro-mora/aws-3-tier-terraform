# ==========================================
# VPC
# ==========================================
resource "aws_vpc" "web" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "vpc-3-tier"
  }
}

# ==========================================
# SUBREDES (2 AZs: eu-south-2a y eu-south-2b)
# ==========================================

# --- Capa Pública (Presentación) ---
resource "aws_subnet" "public_1" {
  vpc_id                  = aws_vpc.web.id
  cidr_block              = var.public_subnet_cidrs[0]
  availability_zone       = var.azs[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "Public-1"
  }
}

resource "aws_subnet" "public_2" {
  vpc_id                  = aws_vpc.web.id
  cidr_block              = var.public_subnet_cidrs[1]
  availability_zone       = var.azs[1]
  map_public_ip_on_launch = true

  tags = {
    Name = "Public-2"
  }
}

# --- Capa Privada (Aplicación) ---
resource "aws_subnet" "private_1" {
  vpc_id            = aws_vpc.web.id
  cidr_block        = var.private_subnet_cidrs[0]
  availability_zone = var.azs[0]

  tags = {
    Name = "Private-1"
  }
}

resource "aws_subnet" "private_2" {
  vpc_id            = aws_vpc.web.id
  cidr_block        = var.private_subnet_cidrs[1]
  availability_zone = var.azs[1]

  tags = {
    Name = "Private-2"
  }
}

# --- Capa Privada (Datos) ---
resource "aws_subnet" "data_1" {
  vpc_id            = aws_vpc.web.id
  cidr_block        = var.data_subnet_cidrs[0]
  availability_zone = var.azs[0]

  tags = {
    Name = "Data-1"
  }
}

resource "aws_subnet" "data_2" {
  vpc_id            = aws_vpc.web.id
  cidr_block        = var.data_subnet_cidrs[1]
  availability_zone = var.azs[1]

  tags = {
    Name = "Data-2"
  }
}
