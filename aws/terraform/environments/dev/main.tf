terraform {
  required_version = ">= 1.7.0"
  required_providers { aws = { source = "hashicorp/aws", version = "~> 5.40" } }
  backend "s3" { bucket = "runnerup-terraform-state-dev"; key = "dev/terraform.tfstate"; region = "us-east-1"; encrypt = true; dynamodb_table = "runnerup-terraform-locks" }
}
provider "aws" { region = var.aws_region; default_tags { tags = { Project = "runnerup", Environment = "dev", ManagedBy = "terraform" } } }

data "aws_caller_identity" "current" {}
data "aws_availability_zones" "available" { state = "available" }
locals { account_id = data.aws_caller_identity.current.account_id; azs = slice(data.aws_availability_zones.available.names, 0, 2); name = "runnerup-dev" }

module "vpc" { source = "../../modules/vpc"; name = local.name; environment = "dev"; cidr = "10.1.0.0/16"; azs = local.azs }
resource "aws_ecr_repository" "api" { name = "${local.name}-api"; image_tag_mutability = "MUTABLE"; image_scanning_configuration { scan_on_push = false }; encryption_configuration { encryption_type = "AES256" } }
module "rds" { source = "../../modules/rds"; name = local.name; environment = "dev"; vpc_id = module.vpc.vpc_id; private_subnet_ids = module.vpc.private_subnet_ids; db_name = "runnerup"; db_username = "runnerup"; instance_class = "db.serverless"; min_capacity = 0.5; max_capacity = 2; allowed_security_groups = [module.ecs.ecs_sg_id] }
module "elasticache" { source = "../../modules/elasticache"; name = local.name; environment = "dev"; vpc_id = module.vpc.vpc_id; private_subnet_ids = module.vpc.private_subnet_ids; node_type = "cache.t4g.micro"; num_cache_nodes = 1; allowed_security_groups = [module.ecs.ecs_sg_id] }
module "s3" { source = "../../modules/s3"; name = local.name; environment = "dev"; account_id = local.account_id }
module "cloudfront" { source = "../../modules/cloudfront"; name = local.name; environment = "dev"; media_bucket_id = module.s3.media_bucket_id; media_bucket_domain = module.s3.media_bucket_domain }
module "alb" { source = "../../modules/alb"; name = local.name; environment = "dev"; vpc_id = module.vpc.vpc_id; public_subnet_ids = module.vpc.public_subnet_ids; certificate_arn = var.acm_certificate_arn; domain_name = "dev.${var.domain_name}" }
module "ecs" { source = "../../modules/ecs"; name = local.name; environment = "dev"; vpc_id = module.vpc.vpc_id; private_subnet_ids = module.vpc.private_subnet_ids; ecr_repository_url = aws_ecr_repository.api.repository_url; alb_target_group_arn = module.alb.target_group_arn; alb_sg_id = module.alb.alb_sg_id; api_desired_count = 1; api_cpu = 256; api_memory = 512; worker_desired_count = 1; db_secret_arn = module.rds.secret_arn; redis_endpoint = module.elasticache.primary_endpoint; s3_bucket_name = module.s3.media_bucket_id; cloudfront_url = module.cloudfront.distribution_url; aws_region = var.aws_region; account_id = local.account_id }

output "api_endpoint" { value = "https://api.dev.${var.domain_name}/v1" }
output "ecr_repository_url" { value = aws_ecr_repository.api.repository_url }
output "alb_dns_name" { value = module.alb.alb_dns_name }
