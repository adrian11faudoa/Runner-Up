#!/usr/bin/env bash
set -euo pipefail
AWS_REGION="${AWS_REGION:-us-east-1}"
ENVIRONMENT="${ENVIRONMENT:-prod}"
APP="runnerup"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
echo "Bootstrapping Runner Up AWS ($ENVIRONMENT) in account $ACCOUNT_ID ($AWS_REGION)"
read -p "Continue? (y/N) " -n 1 -r && echo && [[ $REPLY =~ ^[Yy]$ ]] || exit 0

TF_BUCKET="${APP}-terraform-state-${ENVIRONMENT}"
TF_TABLE="${APP}-terraform-locks"

# S3 state bucket
if ! aws s3 ls "s3://${TF_BUCKET}" 2>/dev/null; then
  aws s3api create-bucket --bucket "$TF_BUCKET" --region "$AWS_REGION" $([ "$AWS_REGION" != "us-east-1" ] && echo "--create-bucket-configuration LocationConstraint=$AWS_REGION")
  aws s3api put-bucket-versioning --bucket "$TF_BUCKET" --versioning-configuration Status=Enabled
  aws s3api put-bucket-encryption --bucket "$TF_BUCKET" --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
  aws s3api put-public-access-block --bucket "$TF_BUCKET" --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
  echo "Created S3 state bucket: $TF_BUCKET"
fi

# DynamoDB lock table
if ! aws dynamodb describe-table --table-name "$TF_TABLE" --region "$AWS_REGION" &>/dev/null; then
  aws dynamodb create-table --table-name "$TF_TABLE" --attribute-definitions AttributeName=LockID,AttributeType=S --key-schema AttributeName=LockID,KeyType=HASH --billing-mode PAY_PER_REQUEST --region "$AWS_REGION"
  aws dynamodb wait table-exists --table-name "$TF_TABLE" --region "$AWS_REGION"
  echo "Created DynamoDB table: $TF_TABLE"
fi

# Secrets Manager (placeholders)
create_secret() {
  local name="$1" value="$2"
  aws secretsmanager describe-secret --secret-id "$name" --region "$AWS_REGION" &>/dev/null || aws secretsmanager create-secret --name "$name" --secret-string "$value" --region "$AWS_REGION" && echo "Created secret: $name"
}
create_secret "runnerup/${ENVIRONMENT}/app" '{"SECRET_KEY":"CHANGE_ME"}'
create_secret "runnerup/${ENVIRONMENT}/stripe" '{"STRIPE_SECRET_KEY":"sk_live_CHANGE_ME","STRIPE_WEBHOOK_SECRET":"whsec_CHANGE_ME","STRIPE_PRO_MONTHLY_PRICE_ID":"price_CHANGE_ME","STRIPE_PRO_YEARLY_PRICE_ID":"price_CHANGE_ME"}'
create_secret "runnerup/${ENVIRONMENT}/openai" '{"OPENAI_API_KEY":"sk-CHANGE_ME"}'
create_secret "runnerup/${ENVIRONMENT}/oauth" '{"GOOGLE_CLIENT_ID":"CHANGE_ME.apps.googleusercontent.com","GOOGLE_CLIENT_SECRET":"CHANGE_ME"}'

# ECR
ECR_REPO="${APP}-${ENVIRONMENT}-api"
aws ecr describe-repositories --repository-names "$ECR_REPO" --region "$AWS_REGION" &>/dev/null || (aws ecr create-repository --repository-name "$ECR_REPO" --image-scanning-configuration scanOnPush=true --encryption-configuration encryptionType=AES256 --region "$AWS_REGION" && echo "Created ECR: $ECR_REPO")

echo ""
echo "Bootstrap complete! Next: fill secrets, run terraform apply, push Docker image."
