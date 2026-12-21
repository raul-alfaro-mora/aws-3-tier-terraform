# ==========================================
# SALIDA A INTERNET (IGW, EIPs y NAT)
# ==========================================
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.web.id

  tags = {
    Name = "igw-3-tier"
  }
}

resource "aws_eip" "nat_1" {
  domain = "vpc"
}

resource "aws_eip" "nat_2" {
  domain = "vpc"
}

resource "aws_nat_gateway" "nat_1" {
  allocation_id = aws_eip.nat_1.id
  subnet_id     = aws_subnet.public_1.id

  tags = {
    Name = "gw-NAT-AZ1"
  }

  depends_on = [aws_internet_gateway.igw]
}

resource "aws_nat_gateway" "nat_2" {
  allocation_id = aws_eip.nat_2.id
  subnet_id     = aws_subnet.public_2.id

  tags = {
    Name = "gw-NAT-AZ2"
  }

  depends_on = [aws_internet_gateway.igw]
}
