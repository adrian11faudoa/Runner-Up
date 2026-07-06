#!/usr/bin/env bash
set -euo pipefail
export AWS_ACCESS_KEY_ID=test
export AWS_SECRET_ACCESS_KEY=test
export AWS_DEFAULT_REGION=us-east-1
ENDPOINT="http://localhost:4566"
echo "Initializing LocalStack..."
for B in runnerup-dev-media runnerup-dev-backups runnerup-dev-exports; do
  aws --endpoint-url=$ENDPOINT s3 mb s3://$B 2>/dev/null || true
  echo "  Created s3://$B"
done
aws --endpoint-url=$ENDPOINT s3api put-bucket-versioning --bucket runnerup-dev-media --versioning-configuration Status=Enabled
for NAME VALUE in   "runnerup/development/app" '{"SECRET_KEY":"dev-secret-key-32-chars-minimum-ok"}'   "runnerup/development/stripe" '{"STRIPE_SECRET_KEY":"sk_test_local","STRIPE_WEBHOOK_SECRET":"whsec_local","STRIPE_PRO_MONTHLY_PRICE_ID":"price_local_m","STRIPE_PRO_YEARLY_PRICE_ID":"price_local_y"}'   "runnerup/development/openai" '{"OPENAI_API_KEY":"sk-local-dev"}'   "runnerup/development/database" '{"database_url":"postgresql+asyncpg://runnerup:runnerup_dev@db:5432/runnerup"}'; do
  aws --endpoint-url=$ENDPOINT secretsmanager create-secret --name "$NAME" --secret-string "$VALUE" 2>/dev/null || true
done
echo "LocalStack ready!"
