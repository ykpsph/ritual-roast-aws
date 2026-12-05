# random suffix for the bucket name to avoid conflicts
resource "random_id" "bucket_suffix" {
    byte_length = 2
}
# sets the bucket name
resource "aws_s3_bucket" "state_bucket" {
    bucket = "terraform-state-${random_id.bucket_suffix.hex}"
}

# enable versioning for the S3 bucket to keep track of state file changes
resource "aws_s3_bucket_versioning" "state_versioning" {
    bucket = aws_s3_bucket.state_bucket.id
    versioning_configuration {
        status = "Enabled"
    }
}

# turn on sse
resource "aws_s3_bucket_server_side_encryption_configuration" "state_sse" {
    bucket = aws_s3_bucket.state_bucket.id
    rule {
        apply_server_side_encryption_by_default {
            sse_algorithm = "AES256"
        }
    }
}

resource "aws_s3_bucket_public_access_block" "state_public_access" {
    bucket = aws_s3_bucket.state_bucket.id
    block_public_acls = true
    block_public_policy = true
    ignore_public_acls = true
    restrict_public_buckets = true
}