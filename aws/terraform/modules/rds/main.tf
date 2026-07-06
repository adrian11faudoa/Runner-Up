variable "name" {}; variable "environment" {}; variable "vpc_id" {}; variable "private_subnet_ids" { type = list(string) }
variable "db_name" { default = "runnerup" }; variable "db_username" { default = "runnerup" }; variable "instance_class" { default = "db.serverless" }
variable "min_capacity" { type = number; default = 0.5 }; variable "max_capacity" { type = number; default = 8 }; variable "allowed_security_groups" { type = list(string); default = [] }

resource "random_password" "db" { length = 32; special = true; override_special = "!#$%&*()-_=+" }
resource "aws_db_subnet_group" "main" { name = "${var.name}-db-subnets"; subnet_ids = var.private_subnet_ids }
resource "aws_rds_cluster_parameter_group" "main" { name = "${var.name}-pg15"; family = "aurora-postgresql15"; parameter { name = "timezone"; value = "UTC" } }
resource "aws_security_group" "rds" { name = "${var.name}-rds-sg"; description = "RDS"; vpc_id = var.vpc_id; dynamic "ingress" { for_each = var.allowed_security_groups; content { from_port = 5432; to_port = 5432; protocol = "tcp"; security_groups = [ingress.value] } } }
resource "aws_rds_cluster" "main" { cluster_identifier = "${var.name}-db"; engine = "aurora-postgresql"; engine_version = "15.4"; database_name = var.db_name; master_username = var.db_username; master_password = random_password.db.result; db_subnet_group_name = aws_db_subnet_group.main.name; vpc_security_group_ids = [aws_security_group.rds.id]; db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.main.name; serverlessv2_scaling_configuration { min_capacity = var.min_capacity; max_capacity = var.max_capacity }; backup_retention_period = 7; storage_encrypted = true; enabled_cloudwatch_logs_exports = ["postgresql"]; deletion_protection = var.environment == "prod"; skip_final_snapshot = var.environment != "prod"; final_snapshot_identifier = "${var.name}-final" }
resource "aws_rds_cluster_instance" "writer" { identifier = "${var.name}-writer"; cluster_identifier = aws_rds_cluster.main.id; instance_class = var.instance_class; engine = aws_rds_cluster.main.engine; engine_version = aws_rds_cluster.main.engine_version; publicly_accessible = false; performance_insights_enabled = true }
resource "aws_secretsmanager_secret" "db" { name = "runnerup/${var.environment}/database"; recovery_window_in_days = 7 }
resource "aws_secretsmanager_secret_version" "db" { secret_id = aws_secretsmanager_secret.db.id; secret_string = jsonencode({ username = var.db_username; password = random_password.db.result; host = aws_rds_cluster.main.endpoint; port = 5432; dbname = var.db_name; database_url = "postgresql+asyncpg://${var.db_username}:${urlencode(random_password.db.result)}@${aws_rds_cluster.main.endpoint}:5432/${var.db_name}" }) }
output "cluster_id" { value = aws_rds_cluster.main.id }
output "writer_endpoint" { value = aws_rds_cluster.main.endpoint; sensitive = true }
output "secret_arn" { value = aws_secretsmanager_secret.db.arn }
output "sg_id" { value = aws_security_group.rds.id }
