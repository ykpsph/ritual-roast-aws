# which plugins to download
terraform {
    required_version = ">= 1.10.0"

    required_providers {
        aws = {
            source = "hashicorp/aws"
            version = "~> 5.0"
        }
        # to zip python files
        archive = {
            source = "hashicorp/archive"
            version = "~> 2.0"
        }
    }
}