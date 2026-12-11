variable "project_name" {
  type    = string
  default = "rr-1"
}

variable "vpc_cidr" {
  type    = string
  default = "10.16.0.0/16"
}

variable "azs" {
  type    = list(string)
  default = ["eu-west-2a", "eu-west-2b"]
}

variable "subnets" {
  description = "List of subnets to create in the VPC"
  type = list(object({
    name   = string
    cidr   = string
    az     = string
    public = bool
    tier   = string
  }))
  default = [
    # Public
    { name = "PublicSubnet-01", cidr = "10.16.0.0/20", az = "eu-west-2a", public = true, tier = "public" },
    { name = "PublicSubnet-02", cidr = "10.16.16.0/20", az = "eu-west-2b", public = true, tier = "public" },
    # Web
    { name = "WebSubnet-01", cidr = "10.16.64.0/20", az = "eu-west-2a", public = false, tier = "web" },
    { name = "WebSubnet-02", cidr = "10.16.80.0/20", az = "eu-west-2b", public = false, tier = "web" },
    # Data
    { name = "DataSubnet-01", cidr = "10.16.128.0/20", az = "eu-west-2a", public = false, tier = "data" },
    { name = "DataSubnet-02", cidr = "10.16.144.0/20", az = "eu-west-2b", public = false, tier = "data" },
  ]
}

variable "app_port" {
  description = "TCP port that the application listens on"
  type        = number
  default     = 5000
}

variable "db_name" {
  description = "initial MySQL database naöme"
  type        = string
  default     = "ritual_roast"
}

variable "db_username" {
  description = "master username for RDS MySQL"
  type        = string
  default     = "admin"
}

variable "db_instance_class" {
  description = "RDS instance type"
  type        = string
  default     = "db.t3.micro"
}