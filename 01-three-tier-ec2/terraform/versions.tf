terraform {
  required_version = ">=1.11.0" # supports native s3 state locking

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {
    bucket       = "rr-1-terraform-state"
    key          = "01-three-tier-ec2/terraform.tfstate"
    region       = "eu-west-2"
    encrypt      = true
    use_lockfile = true
  }
}
provider "aws" {
  region = "eu-west-2"
  default_tags {
    tags = {
      Project   = "${var.project_name}"
      ManagedBy = "Terraform"
    }
  }
}

/*
OKversions.tf		AWS provider & remote state
variables.tf		input variables (CIDRs, instance types, names, tags)
locals.tf		Computed names, common tags, derived values
network.tf		VPC, subnets, IGW, NAT GW, route tables
security.tf		ALB, App/EC2, and RDS security groups
data_storage.tf		S3 bucket, Secrets Manager, RDS Subnet
compute_iam.tf		IAM role / policy / profile, Launch Template, ALB, ASG
outputs.tf		ALB DNS name, RDS endpoint, S3 bucket
*/