# RDS in Data subnets
resource "aws_db_subnet_group" "rds_subnet_group" {
  name        = "${var.project_name}-db-subnet-group"
  description = "Database subnet group : DataSubnet-01 and DataSubnet-02"
  subnet_ids = [
    aws_subnet.data_subnets["DataSubnet-01"].id,
    aws_subnet.data_subnets["DataSubnet-02"].id
  ]
  tags = {
    Name = "${var.project_name}-db-subnet-group"
  }
}

# rds mysql + managed secret
resource "aws_db_instance" "mysql" {
  identifier        = "${var.project_name}-mysql-db"
  engine            = "mysql"
  engine_version    = "8.0"
  instance_class    = var.db_instance_class
  allocated_storage = 20
  db_name           = var.db_name
  username          = var.db_username

  # creates and stores the master password in Secrets Manager
  manage_master_user_password = true
  multi_az                    = true
  db_subnet_group_name        = aws_db_subnet_group.rds_subnet_group.name
  vpc_security_group_ids      = [aws_security_group.db_sg.id]
  publicly_accessible         = false


  skip_final_snapshot = true
  deletion_protection = false

  tags = {
    Name = "${var.project_name}-mysql-db"
  }
}
resource "aws_secretsmanager_secret_rotation" "mysql_rotation" {
  secret_id = aws_db_instance.mysql.master_user_secret[0].secret_arn
  rotation_rules {
    automatically_after_days = 7
  }
}