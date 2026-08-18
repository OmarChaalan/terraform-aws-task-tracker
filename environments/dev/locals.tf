# Local File
locals {
  common_tags = {
    Environment = var.environment
    ManagedBy   = "terraform"
    Owner       = "omar"
    Region      = var.region
    Project     = "cloud-engineering-portfolio"
  }
}