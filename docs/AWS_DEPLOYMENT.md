# Runner Up AWS Deployment Guide

## Architecture
```
Internet → Route53 → ALB → ECS Fargate (API × 2, Worker × 1, Scheduler × 1)
                        ↓
                   Aurora PostgreSQL (Serverless v2)
                   ElastiCache Redis
                   S3 → CloudFront CDN
                   Secrets Manager (all credentials)
                   CloudWatch (logs, alarms, dashboard)
```

**Monthly cost:** ~$125–200/mo (2 Fargate tasks, Aurora Serverless, ElastiCache, ALB)

---

## Step 1: Bootstrap

```bash
chmod +x scripts/bootstrap-aws.sh
./scripts/bootstrap-aws.sh
```

Creates: S3 state bucket, DynamoDB locks, Secrets Manager entries, ECR repo.

---

## Step 2: Issue ACM Certificate

```bash
aws acm request-certificate \
  --domain-name runnerup.app \
  --subject-alternative-names "*.runnerup.app" \
  --validation-method DNS \
  --region us-east-1
```

---

## Step 3: Update Secrets

```bash
aws secretsmanager put-secret-value \
  --secret-id runnerup/prod/app \
  --secret-string '{"SECRET_KEY":"<openssl rand -hex 32>"}'

aws secretsmanager put-secret-value \
  --secret-id runnerup/prod/stripe \
  --secret-string '{"STRIPE_SECRET_KEY":"sk_live_xxx","STRIPE_WEBHOOK_SECRET":"whsec_xxx","STRIPE_PRO_MONTHLY_PRICE_ID":"price_xxx","STRIPE_PRO_YEARLY_PRICE_ID":"price_xxx"}'

aws secretsmanager put-secret-value \
  --secret-id runnerup/prod/openai \
  --secret-string '{"OPENAI_API_KEY":"sk-xxx"}'

aws secretsmanager put-secret-value \
  --secret-id runnerup/prod/oauth \
  --secret-string '{"GOOGLE_CLIENT_ID":"xxx.apps.googleusercontent.com","GOOGLE_CLIENT_SECRET":"xxx"}'
```

---

## Step 4: Terraform

```bash
cd aws/terraform/environments/prod
cp terraform.tfvars.example terraform.tfvars
# Fill in: domain_name, acm_certificate_arn, route53_zone_id, alarm_email
terraform init && terraform plan && terraform apply
```

Takes ~15 minutes.

---

## Step 5: Build & Push Docker Image

```bash
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin <ecr_url>

docker build --target production -t <ecr_url>:latest ./backend
docker push <ecr_url>:latest
```

---

## Step 6: Run Migrations

```bash
./scripts/run-migrations.sh
```

---

## Step 7: Stripe Webhook

1. Dashboard → Developers → Webhooks → Add endpoint: `https://api.runnerup.app/v1/payments/webhook`
2. Events: `customer.subscription.*`, `invoice.*`
3. Update `STRIPE_WEBHOOK_SECRET` in Secrets Manager

---

## Step 8: CI/CD (GitHub Actions)

Add secrets to GitHub repo:
- `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_ACCOUNT_ID`
- `PRIVATE_SUBNET_IDS`, `ECS_SG_ID` (from Terraform outputs)
- `STRIPE_PK_LIVE`, `ADMOB_BANNER_ANDROID`

Push to `main` → automatic deployment.

---

## Operations

```bash
./scripts/deploy.sh status      # Check service status
./scripts/deploy.sh logs api    # Tail API logs
./scripts/deploy.sh deploy      # Force redeploy
./scripts/deploy.sh rollback    # Roll back to previous version
./scripts/deploy.sh scale 4     # Scale API to 4 tasks
```
