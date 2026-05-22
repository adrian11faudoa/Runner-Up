"""
FitFlow Core Config & Security
"""

# ── app/core/config.py ────────────────────────────────────────
from typing import List
from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    # App
    ENVIRONMENT: str = "development"
    DEBUG: bool = True
    ALLOWED_ORIGINS: List[str] = ["http://localhost:3000", "https://fitflow.app"]

    # Database
    DATABASE_URL: str = "postgresql+asyncpg://fitflow:fitflow@localhost:5432/fitflow"
    REDIS_URL: str = "redis://localhost:6379"

    # Auth
    SECRET_KEY: str = "change-me-in-production-min-32-chars-long"
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 30
    REFRESH_TOKEN_EXPIRE_DAYS: int = 30

    # Google OAuth
    GOOGLE_CLIENT_ID: str = ""
    GOOGLE_CLIENT_SECRET: str = ""

    # Apple OAuth
    APPLE_CLIENT_ID: str = "com.yourapp.fitflow"
    APPLE_TEAM_ID: str = ""
    APPLE_KEY_ID: str = ""
    APPLE_PRIVATE_KEY: str = ""

    # Stripe
    STRIPE_SECRET_KEY: str = "sk_test_..."
    STRIPE_WEBHOOK_SECRET: str = "whsec_..."
    STRIPE_PRO_MONTHLY_PRICE_ID: str = "price_..."
    STRIPE_PRO_YEARLY_PRICE_ID: str = "price_..."

    # AWS / Storage
    AWS_ACCESS_KEY_ID: str = ""
    AWS_SECRET_ACCESS_KEY: str = ""
    AWS_S3_BUCKET: str = "fitflow-media"
    AWS_REGION: str = "us-east-1"
    USE_MINIO: bool = True
    MINIO_ENDPOINT: str = "http://minio:9000"

    # OpenAI
    OPENAI_API_KEY: str = ""

    class Config:
        env_file = ".env"
        case_sensitive = True


settings = Settings()
