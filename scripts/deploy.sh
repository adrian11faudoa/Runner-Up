#!/usr/bin/env bash
set -euo pipefail
AWS_REGION="${AWS_REGION:-us-east-1}"
ENVIRONMENT="${ENVIRONMENT:-prod}"
CLUSTER="runnerup-${ENVIRONMENT}-cluster"
API_SERVICE="runnerup-${ENVIRONMENT}-api"
COMMAND="${1:-status}"

case "$COMMAND" in
  deploy)
    echo "Deploying..."
    aws ecs update-service --cluster "$CLUSTER" --service "$API_SERVICE" --force-new-deployment --region "$AWS_REGION" --output text --query 'service.serviceName' | xargs -I{} echo "Triggered: {}"
    aws ecs wait services-stable --cluster "$CLUSTER" --services "$API_SERVICE" --region "$AWS_REGION"
    echo "Deploy complete!"
    ;;
  rollback)
    CURRENT=$(aws ecs describe-services --cluster "$CLUSTER" --services "$API_SERVICE" --region "$AWS_REGION" --query 'services[0].taskDefinition' --output text)
    FAMILY=$(echo "$CURRENT" | cut -d: -f6 | cut -d/ -f2)
    REV=$(echo "$CURRENT" | cut -d: -f7)
    PREV=$((REV-1))
    [ "$PREV" -lt 1 ] && echo "No previous revision" && exit 1
    aws ecs update-service --cluster "$CLUSTER" --service "$API_SERVICE" --task-definition "${FAMILY}:${PREV}" --region "$AWS_REGION" --output text --query 'service.serviceName' > /dev/null
    aws ecs wait services-stable --cluster "$CLUSTER" --services "$API_SERVICE" --region "$AWS_REGION"
    echo "Rolled back to revision $PREV"
    ;;
  status)
    echo "=== Runner Up $ENVIRONMENT Status ==="
    for SVC in "$API_SERVICE" "runnerup-${ENVIRONMENT}-worker" "runnerup-${ENVIRONMENT}-scheduler"; do
      INFO=$(aws ecs describe-services --cluster "$CLUSTER" --services "$SVC" --region "$AWS_REGION" --query 'services[0].{d:desiredCount,r:runningCount}' --output json 2>/dev/null || echo '{"d":0,"r":0}')
      D=$(echo "$INFO" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('d',0))")
      R=$(echo "$INFO" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('r',0))")
      ICON="🟢"; [ "$R" -lt "$D" ] && ICON="🟡"; [ "$R" -eq 0 ] && ICON="🔴"
      echo "$ICON $SVC: $R/$D"
    done
    ;;
  logs)
    SVC="${2:-api}"
    aws logs tail "/ecs/runnerup-${ENVIRONMENT}/${SVC}" --follow --since 10m --region "$AWS_REGION" --format short
    ;;
  scale)
    COUNT="${2:-2}"
    aws ecs update-service --cluster "$CLUSTER" --service "$API_SERVICE" --desired-count "$COUNT" --region "$AWS_REGION" --output text --query 'service.desiredCount' | xargs echo "Scaled to:"
    ;;
  *)
    echo "Usage: $0 {deploy|rollback|status|logs|scale}"; exit 1
    ;;
esac
