variable "region" {
  description = "AWS region for the development environment"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "availability_zones" {
  description = "AZs list to deploy subnets into"
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
}

variable "private_app_subnet_cidrs" {
  description = "CIDR blocks for private subnets for the app"
  type        = list(string)
}

variable "private_db_subnet_cidrs" {
  description = "CIDR blocks for private subnets for the Database"
  type        = list(string)
}

variable "instance_type" {
  description = "EC2 instance type used by the Flask application"
  type        = string
  default     = "t3.micro"
}