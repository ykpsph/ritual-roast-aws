# bucket for source code
resource "aws_s3_bucket" "sc-bucket" {
  bucket        = "${var.project_name}-sc-bucket"
  force_destroy = true
  tags = {
    Name = "${var.project_name}-sc-bucket"
  }
}
# versioning
resource "aws_s3_bucket_versioning" "sc_versioning" {
  bucket = aws_s3_bucket.sc-bucket.id
  versioning_configuration {
    status = "Disabled"
  }
}
# block public access
resource "aws_s3_bucket_public_access_block" "sc_public_access" {
  bucket = aws_s3_bucket.sc-bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}