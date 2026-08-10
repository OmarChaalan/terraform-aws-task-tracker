output "cloudfront_url" {
  description = "Public URL for the Task Tracker application"
  value       = "https://${aws_cloudfront_distribution.app.domain_name}"
}

output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  value       = aws_lb.app.dns_name
}

output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = aws_ecs_cluster.app.name
}

output "ecs_service_name" {
  description = "Name of the ECS Fargate service"
  value       = aws_ecs_service.app.name
}

output "rds_endpoint" {
  description = "Private RDS MySQL endpoint"
  value       = aws_db_instance.app.address
}

output "app_assets_bucket" {
  description = "S3 bucket containing application static assets"
  value       = aws_s3_bucket.app_assets.bucket
}

output "cloudwatch_dashboard" {
  description = "CloudWatch dashboard name"
  value       = aws_cloudwatch_dashboard.app.dashboard_name
}