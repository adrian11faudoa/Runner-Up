#!/usr/bin/env bash
set -euo pipefail
ENVIRONMENT="${ENVIRONMENT:-prod}"
AWS_REGION="${AWS_REGION:-us-east-1}"
CLUSTER="runnerup-${ENVIRONMENT}-cluster"

if [ "$ENVIRONMENT" = "development" ]; then
  cd "$(dirname "$0")/../backend" && alembic upgrade head && echo "Migrations done"
  exit 0
fi

SUBNET=$(aws ssm get-parameter --name "/runnerup/${ENVIRONMENT}/private_subnet_1" --region "$AWS_REGION" --query 'Parameter.Value' --output text 2>/dev/null || echo "")
SG=$(aws ssm get-parameter --name "/runnerup/${ENVIRONMENT}/ecs_sg_id" --region "$AWS_REGION" --query 'Parameter.Value' --output text 2>/dev/null || echo "")
[ -z "$SUBNET" ] && echo "Run terraform apply first" && exit 1

TASK=$(aws ecs run-task --cluster "$CLUSTER" --task-definition "runnerup-${ENVIRONMENT}-migrate" --launch-type FARGATE --network-configuration "awsvpcConfiguration={subnets=[${SUBNET}],securityGroups=[${SG}],assignPublicIp=DISABLED}" --region "$AWS_REGION" --query 'tasks[0].taskArn' --output text)
echo "Migration task: $TASK"
aws ecs wait tasks-stopped --cluster "$CLUSTER" --tasks "$TASK" --region "$AWS_REGION"
EXIT=$(aws ecs describe-tasks --cluster "$CLUSTER" --tasks "$TASK" --region "$AWS_REGION" --query 'tasks[0].containers[0].exitCode' --output text)
[ "$EXIT" = "0" ] && echo "Migrations complete!" || (echo "Migrations FAILED (exit $EXIT)" && exit 1)
