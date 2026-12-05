terraform {
    backend "s3" {
        bucket = "terraform-state-e59d"
        key    = "ritual-roast-serverless/terraform.tfstate"
        region = "eu-west-2"
        encrypt = true
        use_lockfile = true
    }
}