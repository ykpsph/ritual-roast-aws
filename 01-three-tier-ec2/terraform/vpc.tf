# VPC
resource "aws_vpc" "rr-vpc" {
  cidr_block           = var.vpc_cidr
  instance_tenancy     = "default"
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# Subnets
resource "aws_subnet" "public_subnet-1" {
  vpc_id                  = aws_vpc.rr-vpc.id
  cidr_block              = var.subnets[0].cidr
  availability_zone       = var.subnets[0].az
  map_public_ip_on_launch = var.subnets[0].public
  tags                    = { Name = "${var.subnets[0].name}" }
}
resource "aws_subnet" "public_subnet-2" {
  vpc_id                  = aws_vpc.rr-vpc.id
  cidr_block              = var.subnets[1].cidr
  availability_zone       = var.subnets[1].az
  map_public_ip_on_launch = var.subnets[1].public
  tags                    = { Name = "${var.subnets[1].name}" }

}
resource "aws_subnet" "web_subnets" {
  for_each                = { for s in var.subnets : s.name => s if s.tier == "web" }
  vpc_id                  = aws_vpc.rr-vpc.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = each.value.public
  tags = {
    Name = each.value.name
  }
}
resource "aws_subnet" "data_subnets" {
  for_each                = { for s in var.subnets : s.name => s if s.tier == "data" }
  vpc_id                  = aws_vpc.rr-vpc.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = each.value.public
  tags = {
    Name = each.value.name
  }
}

# IGW
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.rr-vpc.id
  tags = {
    Name = "${var.project_name}-igw"
  }
}

# EIP (for NATGW)
resource "aws_eip" "nat_eip" {
  domain = "vpc"
  tags = {
    Name = "${var.project_name}-nat-eip"
  }
}
# NAT GW
resource "aws_nat_gateway" "nat_gw" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.public_subnet-1.id
  tags = {
    Name = "${var.project_name}-nat_gw"
  }
  depends_on = [aws_internet_gateway.igw]
}
# RT