terraform {
  backend "s3" {
    bucket         = "omar-chaalan-task-tracker-tfstate"
    key            = "environments/dev/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "task-tracker-terraform-locks"
    encrypt        = true
  }
}