variable "name" {}; variable "environment" {}; variable "account_id" {}

resource "aws_s3_bucket" "media" { bucket = "${var.name}-media-${var.account_id}" }
resource "aws_s3_bucket_versioning" "media" { bucket = aws_s3_bucket.media.id; versioning_configuration { status = "Enabled" } }
resource "aws_s3_bucket_server_side_encryption_configuration" "media" { bucket = aws_s3_bucket.media.id; rule { apply_server_side_encryption_by_default { sse_algorithm = "AES256" } } }
resource "aws_s3_bucket_public_access_block" "media" { bucket = aws_s3_bucket.media.id; block_public_acls = true; block_public_policy = true; ignore_public_acls = true; restrict_public_buckets = true }
resource "aws_s3_bucket_lifecycle_configuration" "media" { bucket = aws_s3_bucket.media.id; rule { id = "cleanup"; status = "Enabled"; filter {}; abort_incomplete_multipart_upload { days_after_initiation = 7 } } }

resource "aws_s3_bucket" "exports" { bucket = "${var.name}-exports-${var.account_id}" }
resource "aws_s3_bucket_server_side_encryption_configuration" "exports" { bucket = aws_s3_bucket.exports.id; rule { apply_server_side_encryption_by_default { sse_algorithm = "AES256" } } }
resource "aws_s3_bucket_public_access_block" "exports" { bucket = aws_s3_bucket.exports.id; block_public_acls = true; block_public_policy = true; ignore_public_acls = true; restrict_public_buckets = true }
resource "aws_s3_bucket_lifecycle_configuration" "exports" { bucket = aws_s3_bucket.exports.id; rule { id = "expire"; status = "Enabled"; filter {}; expiration { days = 1 } } }

resource "aws_s3_bucket" "backups" { bucket = "${var.name}-backups-${var.account_id}" }
resource "aws_s3_bucket_server_side_encryption_configuration" "backups" { bucket = aws_s3_bucket.backups.id; rule { apply_server_side_encryption_by_default { sse_algorithm = "AES256" } } }
resource "aws_s3_bucket_public_access_block" "backups" { bucket = aws_s3_bucket.backups.id; block_public_acls = true; block_public_policy = true; ignore_public_acls = true; restrict_public_buckets = true }
resource "aws_s3_bucket_lifecycle_configuration" "backups" { bucket = aws_s3_bucket.backups.id; rule { id = "expire-90d"; status = "Enabled"; filter {}; expiration { days = 90 }; transition { days = 30; storage_class = "STANDARD_IA" } } }

output "media_bucket_id" { value = aws_s3_bucket.media.id }
output "media_bucket_domain" { value = aws_s3_bucket.media.bucket_regional_domain_name }
output "backups_bucket_id" { value = aws_s3_bucket.backups.id }
output "exports_bucket_id" { value = aws_s3_bucket.exports.id }
