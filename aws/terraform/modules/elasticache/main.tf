variable "name" {}; variable "environment" {}; variable "vpc_id" {}; variable "private_subnet_ids" { type = list(string) }
variable "node_type" { default = "cache.t4g.micro" }; variable "num_cache_nodes" { type = number; default = 1 }; variable "allowed_security_groups" { type = list(string); default = [] }

resource "aws_elasticache_subnet_group" "main" { name = "${var.name}-redis"; subnet_ids = var.private_subnet_ids }
resource "aws_security_group" "redis" { name = "${var.name}-redis-sg"; vpc_id = var.vpc_id; dynamic "ingress" { for_each = var.allowed_security_groups; content { from_port = 6379; to_port = 6379; protocol = "tcp"; security_groups = [ingress.value] } } }
resource "random_password" "auth" { length = 32; special = false }
resource "aws_elasticache_replication_group" "main" { replication_group_id = "${var.name}-redis"; description = "Runner Up Redis"; node_type = var.node_type; num_cache_clusters = var.num_cache_nodes; port = 6379; parameter_group_name = "default.redis7"; engine_version = "7.1"; subnet_group_name = aws_elasticache_subnet_group.main.name; security_group_ids = [aws_security_group.redis.id]; auth_token = random_password.auth.result; transit_encryption_enabled = true; at_rest_encryption_enabled = true; snapshot_retention_limit = 3; automatic_failover_enabled = var.num_cache_nodes > 1 }
output "primary_endpoint" { value = aws_elasticache_replication_group.main.primary_endpoint_address }
output "cluster_id" { value = aws_elasticache_replication_group.main.id }
output "auth_token" { value = random_password.auth.result; sensitive = true }
