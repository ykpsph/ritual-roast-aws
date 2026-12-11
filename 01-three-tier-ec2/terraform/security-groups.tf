

# loadbalancer sg
resource "aws_security_group" "lb_sg" {
  name        = "${var.project_name}-LoadBalancer-SG"
  description = "Allow HTTP inbound traffic from the internet to the ALB"
  vpc_id      = aws_vpc.rr-vpc.id

  tags = {
    Name = "${var.project_name}-LoadBalancer-SG"
  }
}
resource "aws_vpc_security_group_ingress_rule" "lb_http_in" {
  security_group_id = aws_security_group.lb_sg.id
  description       = "Allow HTTP from anywhere"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  ip_protocol       = "tcp"
  to_port           = 80
}
resource "aws_vpc_security_group_egress_rule" "lb_all_out" {
  security_group_id = aws_security_group.lb_sg.id
  description       = "Allow all outbound traffic from ALB"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = -1 # all.(protocols + ports)
}


# webapp sg
resource "aws_security_group" "web_app_sg" {
  name        = "${var.project_name}-Web-App-SG"
  description = "Allow traffic on app port only from LoadBalancer-SG"
  vpc_id      = aws_vpc.rr-vpc.id
  tags = {
    Name = "${var.project_name}-Web-App-SG"
  }
}
resource "aws_vpc_security_group_ingress_rule" "web_app-in" {
  security_group_id = aws_security_group.web_app_sg.id
  description       = "Allow TCP 5000 from LoadBalancer-SG"

  referenced_security_group_id = aws_security_group.lb_sg.id

  from_port   = var.app_port
  ip_protocol = "tcp"
  to_port     = var.app_port
}
resource "aws_vpc_security_group_egress_rule" "web_app_all_out" {
  security_group_id = aws_security_group.web_app_sg.id
  description       = "Allow all outbound traffic (S3, Secrets Manager, RDS, NAT)"

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "-1"
}


# database sg
resource "aws_security_group" "db_sg" {
  name        = "${var.project_name}-Database-SG"
  description = "Allow MySQL traffic from Web-App-SG and Secrets Manager rotation Lambda"
  vpc_id      = aws_vpc.rr-vpc.id

  tags = {
    Name = "${var.project_name}-Database-SG"
  }
}
# from webapp tier
resource "aws_vpc_security_group_ingress_rule" "db_from_web_app" {
  security_group_id            = aws_security_group.db_sg.id
  description                  = "Allow MySQL (3306) from Web-App-SG"
  referenced_security_group_id = aws_security_group.web_app_sg.id

  from_port   = 3306
  ip_protocol = "tcp"
  to_port     = 3306
}
# self referencing rule for Secrets Manager
resource "aws_vpc_security_group_ingress_rule" "db_self_rotation" {
  security_group_id            = aws_security_group.db_sg.id
  description                  = "Allow MySQL (3306) from Database-SG itself for Secrets Manager rotation"
  referenced_security_group_id = aws_security_group.db_sg.id

  from_port   = 3306
  ip_protocol = "tcp"
  to_port     = 3306
}
resource "aws_vpc_security_group_egress_rule" "db_all_out" {
  security_group_id = aws_security_group.db_sg.id
  description       = "Allow outbound traffic"

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "-1"
}