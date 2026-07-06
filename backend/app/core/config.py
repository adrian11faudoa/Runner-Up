import json, os, logging
from typing import List
from functools import lru_cache
from pydantic_settings import BaseSettings

logger = logging.getLogger(__name__)

class Settings(BaseSettings):
    ENVIRONMENT: str = "development"
    DEBUG: bool = True
    AWS_REGION: str = "us-east-1"
    ALLOWED_ORIGINS: List[str] = ["http://localhost:3000","https://runnerup.app"]
    DATABASE_URL: str = ""
    REDIS_URL: str = ""
    SECRET_KEY: str = "change-me-in-production-32-chars"
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 30
    REFRESH_TOKEN_EXPIRE_DAYS: int = 30
    GOOGLE_CLIENT_ID: str = ""
    GOOGLE_CLIENT_SECRET: str = ""
    STRIPE_SECRET_KEY: str = "sk_test_placeholder"
    STRIPE_WEBHOOK_SECRET: str = "whsec_placeholder"
    STRIPE_PRO_MONTHLY_PRICE_ID: str = "price_placeholder"
    STRIPE_PRO_YEARLY_PRICE_ID: str = "price_placeholder"
    AWS_S3_BUCKET: str = ""
    AWS_S3_EXPORTS_BUCKET: str = ""
    CDN_BASE_URL: str = ""
    OPENAI_API_KEY: str = ""
    USE_MINIO: bool = False
    MINIO_ENDPOINT: str = ""
    SES_FROM_EMAIL: str = "noreply@runnerup.app"
    SES_FROM_NAME: str = "Runner Up"
    ADMIN_API_KEY: str = "change-me"

    class Config:
        env_file = ".env"
        case_sensitive = True

@lru_cache()
def get_settings() -> Settings:
    s = Settings()
    if s.ENVIRONMENT in ("prod","staging") and not s.DATABASE_URL:
        try:
            import boto3
            client = boto3.client("secretsmanager", region_name=s.AWS_REGION)
            secret = json.loads(client.get_secret_value(SecretId=f"runnerup/{s.ENVIRONMENT}/database")["SecretString"])
            object.__setattr__(s, "DATABASE_URL", secret.get("database_url",""))
        except Exception as e:
            logger.warning(f"Could not fetch DB secret: {e}")
    return s

settings = get_settings()
