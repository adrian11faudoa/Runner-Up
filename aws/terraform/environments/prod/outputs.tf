output "api_endpoint" { value = "https://api.${var.domain_name}/v1" }
output "alb_dns_name" { value = module.alb.alb_dns_name }
output "ecr_repository_url" { value = aws_ecr_repository.api.repository_url }
output "ecs_cluster_name" { value = module.ecs.cluster_name }
output "rds_secret_arn" { value = module.rds.secret_arn }
output "media_bucket_name" { value = module.s3.media_bucket_id }
output "cloudfront_url" { value = module.cloudfront.distribution_url }
output "cloudwatch_dashboard" { value = module.monitoring.dashboard_url }
