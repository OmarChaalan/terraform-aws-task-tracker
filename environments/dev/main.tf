module "vpc" {
  source = "../../modules/vpc"

  environment              = var.environment
  vpc_cidr                 = var.vpc_cidr
  availability_zones       = var.availability_zones
  public_subnet_cidrs      = var.public_subnet_cidrs
  private_app_subnet_cidrs = var.private_app_subnet_cidrs
  private_db_subnet_cidrs  = var.private_db_subnet_cidrs
  common_tags              = local.common_tags
}

resource "aws_security_group" "alb_sg" {
  vpc_id      = module.vpc.vpc_id
  name        = "${var.environment}-alb-sg"
  description = "Security Group for the Application Load balancers"

  tags = merge(local.common_tags, {
    Name = "${var.environment}-alb-sg"
  })
}

resource "aws_security_group" "app_sg" {
  vpc_id      = module.vpc.vpc_id
  name        = "${var.environment}-app-sg"
  description = "Security Group for Flask EC2 Instances"

  tags = merge(local.common_tags, {
    Name = "${var.environment}-app-sg"
  })
}

resource "aws_security_group" "db_sg" {
  vpc_id      = module.vpc.vpc_id
  name        = "${var.environment}-db-sg"
  description = "Security Group for RDS MySQL"

  tags = merge(local.common_tags, {
    Name = "${var.environment}-db-sg"
  })
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb_sg.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 80
  to_port     = 80
  ip_protocol = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  security_group_id = aws_security_group.alb_sg.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 443
  to_port     = 443
  ip_protocol = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "alb-to-app" {
  security_group_id = aws_security_group.alb_sg.id

  referenced_security_group_id = aws_security_group.app_sg.id

  from_port   = 5000
  to_port     = 5000
  ip_protocol = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id = aws_security_group.app_sg.id

  referenced_security_group_id = aws_security_group.alb_sg.id

  from_port   = 5000
  to_port     = 5000
  ip_protocol = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "app_to_db" {
  security_group_id = aws_security_group.app_sg.id

  referenced_security_group_id = aws_security_group.db_sg.id

  from_port   = 3306
  to_port     = 3306
  ip_protocol = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "app_http" {
  security_group_id = aws_security_group.app_sg.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 80
  to_port     = 80
  ip_protocol = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "app_https" {
  security_group_id = aws_security_group.app_sg.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 443
  to_port     = 443
  ip_protocol = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  security_group_id = aws_security_group.db_sg.id

  referenced_security_group_id = aws_security_group.app_sg.id

  from_port   = 3306
  to_port     = 3306
  ip_protocol = "tcp"
}

resource "aws_lb" "app" {
  name               = "${var.environment}-task-tracker-alb"
  internal           = false
  load_balancer_type = "application"

  security_groups = [
    aws_security_group.alb_sg.id
  ]

  subnets = module.vpc.public_subnet_ids

  tags = merge(local.common_tags, {
    Name = "${var.environment}-task-tracker-alb"
  })
}

resource "aws_lb_listener" "app" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.ecs.arn
  }
}


resource "aws_db_subnet_group" "app" {
  name = "${var.environment}-task-tracker-db-subnet-group"

  subnet_ids = module.vpc.private_db_subnet_ids

  tags = merge(local.common_tags, {
    Name = "${var.environment}-task-tracker-db-subnet-group"
  })
}

resource "aws_db_instance" "app" {
  identifier = "${var.environment}-task-tracker-db"

  engine         = "mysql"
  instance_class = "db.t3.micro"

  allocated_storage     = 20
  max_allocated_storage = 100
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = "task_tracker"
  username = "taskadmin"

  manage_master_user_password = true

  db_subnet_group_name = aws_db_subnet_group.app.name

  vpc_security_group_ids = [
    aws_security_group.db_sg.id
  ]

  publicly_accessible = false
  multi_az            = true

  backup_retention_period = 1

  auto_minor_version_upgrade = true

  deletion_protection = false
  skip_final_snapshot = true

  tags = merge(local.common_tags, {
    Name = "${var.environment}-task-tracker-db"
  })
}

resource "aws_ssm_parameter" "db_endpoint" {
  name  = "/task-tracker/${var.environment}/db/endpoint"
  type  = "String"
  value = aws_db_instance.app.address

  tags = local.common_tags
}

resource "aws_ssm_parameter" "db_name" {
  name  = "/task-tracker/${var.environment}/db/name"
  type  = "String"
  value = aws_db_instance.app.db_name

  tags = local.common_tags
}

resource "aws_ssm_parameter" "db_username" {
  name  = "/task-tracker/${var.environment}/db/username"
  type  = "String"
  value = aws_db_instance.app.username

  tags = local.common_tags
}

resource "aws_ssm_parameter" "db_port" {
  name  = "/task-tracker/${var.environment}/db/port"
  type  = "String"
  value = tostring(aws_db_instance.app.port)

  tags = local.common_tags
}

data "aws_caller_identity" "current" {}


resource "aws_s3_bucket" "app_assets" {
  bucket        = "${var.environment}-task-tracker-assets-${data.aws_caller_identity.current.account_id}"
  force_destroy = true

  tags = merge(local.common_tags, {
    Name = "${var.environment}-task-tracker-assets"
  })
}


resource "aws_s3_bucket_versioning" "app_assets" {
  bucket = aws_s3_bucket.app_assets.id

  versioning_configuration {
    status = "Enabled"
  }
}


resource "aws_s3_bucket_server_side_encryption_configuration" "app_assets" {
  bucket = aws_s3_bucket.app_assets.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}


resource "aws_s3_bucket_public_access_block" "app_assets" {
  bucket = aws_s3_bucket.app_assets.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}


resource "aws_s3_object" "styles_css" {
  bucket = aws_s3_bucket.app_assets.id
  key    = "static/styles.css"
  source = "${path.module}/../../app/static/styles.css"

  etag = filemd5("${path.module}/../../app/static/styles.css")

  content_type = "text/css"
}

resource "aws_cloudfront_origin_access_control" "app_assets" {
  name                              = "${var.environment}-task-tracker-oac"
  description                       = "OAC for task tracker private S3 assets"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "app" {

  origin {
    domain_name = aws_lb.app.dns_name
    origin_id   = "task-tracker-alb"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only"


      origin_ssl_protocols = [
        "TLSv1.2"
      ]
    }
  }

  origin {
    domain_name              = aws_s3_bucket.app_assets.bucket_regional_domain_name
    origin_id                = "task-tracker-s3"
    origin_access_control_id = aws_cloudfront_origin_access_control.app_assets.id
  }

  enabled = true

  default_cache_behavior {
    target_origin_id = "task-tracker-alb"

    allowed_methods = [
      "GET",
      "HEAD",
      "OPTIONS",
      "PUT",
      "POST",
      "PATCH",
      "DELETE"
    ]

    cached_methods = [
      "GET",
      "HEAD"
    ]

    viewer_protocol_policy = "redirect-to-https"
    compress               = true

    forwarded_values {
      query_string = true

      cookies {
        forward = "all"
      }
    }

    # Do NOT cache dynamic Flask pages
    min_ttl     = 0
    default_ttl = 0
    max_ttl     = 0
  }

  ordered_cache_behavior {
    path_pattern     = "/static/*"
    target_origin_id = "task-tracker-s3"

    allowed_methods = [
      "GET",
      "HEAD"
    ]

    cached_methods = [
      "GET",
      "HEAD"
    ]

    viewer_protocol_policy = "redirect-to-https"
    compress               = true

    forwarded_values {
      query_string = false

      cookies {
        forward = "none"
      }
    }

    min_ttl     = 0
    default_ttl = 3600
    max_ttl     = 86400
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = merge(local.common_tags, {
    Name = "${var.environment}-task-tracker-cloudfront"
  })
}

resource "aws_s3_bucket_policy" "app_assets" {
  bucket = aws_s3_bucket.app_assets.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "AllowCloudFrontReadStatic"
        Effect = "Allow"

        Principal = {
          Service = "cloudfront.amazonaws.com"
        }

        Action = [
          "s3:GetObject"
        ]

        Resource = [
          "${aws_s3_bucket.app_assets.arn}/static/*"
        ]

        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.app.arn
          }
        }
      }
    ]
  })
}

resource "aws_cloudwatch_metric_alarm" "alb_5xx" {
  alarm_name        = "${var.environment}-task-tracker-alb-5xx"
  alarm_description = "Alerts when the ALB returns too many HTTP 5xx errors"

  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2

  namespace   = "AWS/ApplicationELB"
  metric_name = "HTTPCode_ELB_5XX_Count"

  period    = 60
  statistic = "Sum"
  threshold = 5

  dimensions = {
    LoadBalancer = aws_lb.app.arn_suffix
  }

  treat_missing_data = "notBreaching"

  tags = merge(local.common_tags, {
    Name = "${var.environment}-task-tracker-alb-5xx"
  })
}

resource "aws_cloudwatch_metric_alarm" "ecs_cpu_high" {
  alarm_name        = "${var.environment}-task-tracker-ecs-high-cpu"
  alarm_description = "Alerts when average ECS service CPU utilization is high"

  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2

  namespace   = "AWS/ECS"
  metric_name = "CPUUtilization"
  statistic   = "Average"

  period    = 300
  threshold = 70

  dimensions = {
    ClusterName = aws_ecs_cluster.app.name
    ServiceName = aws_ecs_service.app.name
  }

  treat_missing_data = "notBreaching"

  tags = merge(local.common_tags, {
    Name = "${var.environment}-task-tracker-ecs-high-cpu"
  })
}

resource "aws_cloudwatch_metric_alarm" "rds_free_storage_low" {
  alarm_name        = "${var.environment}-task-tracker-rds-low-storage"
  alarm_description = "Alerts when RDS free storage falls below 2 GB"

  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2

  namespace   = "AWS/RDS"
  metric_name = "FreeStorageSpace"
  statistic   = "Average"

  period    = 300
  threshold = 2147483648 # 2 GB in Bytes

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.app.identifier
  }

  treat_missing_data = "notBreaching"

  tags = merge(local.common_tags, {
    Name = "${var.environment}-task-tracker-rds-low-storage"
  })
}

resource "aws_cloudwatch_dashboard" "app" {
  dashboard_name = "${var.environment}-task-tracker-dashboard"

  dashboard_body = jsonencode({
    widgets = [

      # --------------------------------------------------
      # ALB 5XX Errors
      # --------------------------------------------------
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 8
        height = 6

        properties = {
          title  = "ALB 5XX Errors"
          region = var.region
          view   = "timeSeries"

          metrics = [
            [
              "AWS/ApplicationELB",
              "HTTPCode_ELB_5XX_Count",
              "LoadBalancer",
              aws_lb.app.arn_suffix
            ]
          ]

          period = 60
          stat   = "Sum"
        }
      },

      # --------------------------------------------------
      # ECS Service CPU
      # --------------------------------------------------
      {
        type   = "metric"
        x      = 8
        y      = 0
        width  = 8
        height = 6

        properties = {
          title  = "ECS Service Average CPU"
          region = var.region
          view   = "timeSeries"

          metrics = [
            [
              "AWS/ECS",
              "CPUUtilization",
              "ClusterName",
              aws_ecs_cluster.app.name,
              "ServiceName",
              aws_ecs_service.app.name
            ]
          ]

          period = 300
          stat   = "Average"
        }
      },

      # --------------------------------------------------
      # RDS Free Storage
      # --------------------------------------------------
      {
        type   = "metric"
        x      = 16
        y      = 0
        width  = 8
        height = 6

        properties = {
          title  = "RDS Free Storage"
          region = var.region
          view   = "timeSeries"

          metrics = [
            [
              "AWS/RDS",
              "FreeStorageSpace",
              "DBInstanceIdentifier",
              aws_db_instance.app.identifier
            ]
          ]

          period = 300
          stat   = "Average"
        }
      }
    ]
  })
}

resource "aws_ecr_repository" "app" {
  name                 = "${var.environment}-task-tracker"
  image_tag_mutability = "MUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = merge(local.common_tags, {
    Name = "${var.environment}-task-tracker-ecr"
  })
}