variable "aws_region" {
  description = "The region to deploy resources in"
  type        = string
  default     = "eu-west-2"
}

variable "project_name" {
  description = "The name of the project"
  type        = string
  default     = "ritual-roast-serverless"
}

variable "environment" {
  description = "The environment to deploy resources in"
  type        = string
  default     = "prod"
}

# set in .tfvars
variable "alert_email" {
  description = "The email address to receive CloudWatch alarm notifications"
  type        = string
}