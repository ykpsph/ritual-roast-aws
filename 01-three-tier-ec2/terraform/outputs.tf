output "alb_dns_url" {
  description = "Public URL of the Ritual Roast Application Load Balancer"
  value       = "http://${aws_lb.alb.dns_name}"
}

output "s3_source_code_bucket" {
  description = "S3 bucket name where application source code should be uploaded"
  value       = aws_s3_bucket.sc-bucket.id
}

output "rds_endpoint" {
  description = "RDS MySQL database endpoint"
  value       = aws_db_instance.mysql.address
}
