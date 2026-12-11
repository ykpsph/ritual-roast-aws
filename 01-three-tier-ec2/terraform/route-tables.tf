# public rt
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.rr-vpc.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = {
    Name = "${var.project_name}-public-rt"
  }
}


# private rt
resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.rr-vpc.id
  route {
    cidr_block = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat_gw.id
  }
  tags = {
    Name = "${var.project_name}-private-rt"
  }
}

# associations
resource "aws_route_table_association" "public_1" {
  subnet_id      = aws_subnet.public_subnet-1.id
  route_table_id = aws_route_table.public_rt.id
}
resource "aws_route_table_association" "public_2" {
  subnet_id      = aws_subnet.public_subnet-2.id
  route_table_id = aws_route_table.public_rt.id
}
resource "aws_route_table_association" "web" {
  for_each       = aws_subnet.web_subnets
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private_rt.id
}
resource "aws_route_table_association" "data" {
  for_each       = aws_subnet.data_subnets
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private_rt.id
}