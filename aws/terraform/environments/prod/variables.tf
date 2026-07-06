variable "aws_region" { type = string; default = "us-east-1" }
variable "environment" { type = string; default = "prod" }
variable "domain_name" { type = string }
variable "acm_certificate_arn" { type = string }
variable "route53_zone_id" { type = string; default = "" }
variable "alarm_email" { type = string }
variable "vpc_cidr" { type = string; default = "10.0.0.0/16" }
variable "rds_instance_class" { type = string; default = "db.serverless" }
variable "rds_min_capacity" { type = number; default = 0.5 }
variable "rds_max_capacity" { type = number; default = 8 }
variable "redis_node_type" { type = string; default = "cache.t4g.micro" }
variable "redis_num_nodes" { type = number; default = 1 }
variable "api_desired_count" { type = number; default = 2 }
variable "api_cpu" { type = number; default = 512 }
variable "api_memory" { type = number; default = 1024 }
variable "worker_desired_count" { type = number; default = 1 }
