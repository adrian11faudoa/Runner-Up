variable "aws_region" { type = string; default = "us-east-1" }
variable "domain_name" { type = string; description = "Root domain" }
variable "acm_certificate_arn" { type = string; description = "ACM cert ARN" }
