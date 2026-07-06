terraform {
  required_version = ">= 1.7.0"
  required_providers { aws = { source = "hashicorp/aws", version = "~> 5.40" } }
  backend "s3" { bucket = "runnerup-terraform-state-prod"; key = "prod/terraform.tfstate"; region = "us-east-1"; encrypt = true; dynamodb_table = "runnerup-terraform-locks" }
}
provider "aws" { region = var.aws_region; default_tags { tags = { Project = "runnerup", Environment = "prod", ManagedBy = "terraform" } } }

data "aws_caller_identity" "current" {}
data "aws_availability_zones" "available" { state = "available" }
locals { account_id = data.aws_caller_identity.current.account_id; azs = slice(data.aws_availability_zones.available.names, 0, 3); name = "runnerup-prod" }

module "vpc" { source = "../../modules/vpc"; name = local.name; environment = var.environment; cidr = var.vpc_cidr; azs = local.azs }

resource "aws_ecr_repository" "api" { name = "${local.name}-api"; image_tag_mutability = "MUTABLE"; image_scanning_configuration { scan_on_push = true }; encryption_configuration { encryption_type = "AES256" } }
resource "aws_ecr_lifecycle_policy" "api" { repository = aws_ecr_repository.api.name; policy = jsonencode({ rules = [{ rulePriority = 1; description = "Keep last 10 images"; selection = { tagStatus = "any"; countType = "imageCountMoreThan"; countNumber = 10 }; action = { type = "expire" } }] }) }

module "rds" { source = "../../modules/rds"; name = local.name; environment = var.environment; vpc_id = module.vpc.vpc_id; private_subnet_ids = module.vpc.private_subnet_ids; db_name = "runnerup"; db_username = "runnerup"; instance_class = var.rds_instance_class; min_capacity = var.rds_min_capacity; max_capacity = var.rds_max_capacity; allowed_security_groups = [module.ecs.ecs_sg_id] }
module "elasticache" { source = "../../modules/elasticache"; name = local.name; environment = var.environment; vpc_id = module.vpc.vpc_id; private_subnet_ids = module.vpc.private_subnet_ids; node_type = var.redis_node_type; num_cache_nodes = var.redis_num_nodes; allowed_security_groups = [module.ecs.ecs_sg_id] }
module "s3" { source = "../../modules/s3"; name = local.name; environment = var.environment; account_id = local.account_id }
module "cloudfront" { source = "../../modules/cloudfront"; name = local.name; environment = var.environment; media_bucket_id = module.s3.media_bucket_id; media_bucket_domain = module.s3.media_bucket_domain }
module "alb" { source = "../../modules/alb"; name = local.name; environment = var.environment; vpc_id = module.vpc.vpc_id; public_subnet_ids = module.vpc.public_subnet_ids; certificate_arn = var.acm_certificate_arn; domain_name = var.domain_name }
module "ecs" { source = "../../modules/ecs"; name = local.name; environment = var.environment; vpc_id = module.vpc.vpc_id; private_subnet_ids = module.vpc.private_subnet_ids; ecr_repository_url = aws_ecr_repository.api.repository_url; alb_target_group_arn = module.alb.target_group_arn; alb_sg_id = module.alb.alb_sg_id; api_desired_count = var.api_desired_count; api_cpu = var.api_cpu; api_memory = var.api_memory; worker_desired_count = var.worker_desired_count; db_secret_arn = module.rds.secret_arn; redis_endpoint = module.elasticache.primary_endpoint; s3_bucket_name = module.s3.media_bucket_id; cloudfront_url = module.cloudfront.distribution_url; aws_region = var.aws_region; account_id = local.account_id }
module "monitoring" { source = "../../modules/monitoring"; name = local.name; environment = var.environment; ecs_cluster_name = module.ecs.cluster_name; ecs_api_service_name = module.ecs.api_service_name; rds_cluster_id = module.rds.cluster_id; redis_cluster_id = module.elasticache.cluster_id; alb_arn_suffix = module.alb.alb_arn_suffix; alarm_email = var.alarm_email }

resource "aws_route53_record" "api" { count = var.route53_zone_id != "" ? 1 : 0; zone_id = var.route53_zone_id; name = "api.${var.domain_name}"; type = "A"; alias { name = module.alb.alb_dns_name; zone_id = module.alb.alb_zone_id; evaluate_target_health = true } }
