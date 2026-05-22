"""
FitFlow API — Main Application Entry Point
FastAPI + PostgreSQL + Redis
"""

from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.gzip import GZipMiddleware
from fastapi.responses import ORJSONResponse
from prometheus_fastapi_instrumentator import Instrumentator
from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.util import get_remote_address

from app.core.config import settings
from app.core.database import engine, Base
from app.middleware.logging import LoggingMiddleware
from app.middleware.auth import AuthMiddleware

# Route imports
from app.api.v1 import (
    auth,
    users,
    workouts,
    analytics,
    social,
    challenges,
    ai_coaching,
    payments,
    sync,
    admin,
)


# ─────────────────────────────────────────────
# Lifespan (startup/shutdown)
# ─────────────────────────────────────────────
@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifespan events."""
    # Startup
    print("🚀 FitFlow API starting up...")
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    yield
    # Shutdown
    print("👋 FitFlow API shutting down...")
    await engine.dispose()


# ─────────────────────────────────────────────
# Rate Limiter
# ─────────────────────────────────────────────
limiter = Limiter(key_func=get_remote_address)


# ─────────────────────────────────────────────
# App Factory
# ─────────────────────────────────────────────
def create_app() -> FastAPI:
    app = FastAPI(
        title="FitFlow API",
        description="Professional fitness tracking platform API",
        version="1.0.0",
        docs_url="/docs" if settings.DEBUG else None,
        redoc_url="/redoc" if settings.DEBUG else None,
        default_response_class=ORJSONResponse,
        lifespan=lifespan,
    )

    # Middleware
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.ALLOWED_ORIGINS,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )
    app.add_middleware(GZipMiddleware, minimum_size=1000)
    app.add_middleware(LoggingMiddleware)

    # Rate limiting
    app.state.limiter = limiter
    app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

    # Prometheus metrics
    Instrumentator().instrument(app).expose(app, endpoint="/metrics")

    # Register routers
    prefix = "/v1"
    app.include_router(auth.router,        prefix=f"{prefix}/auth",        tags=["Authentication"])
    app.include_router(users.router,       prefix=f"{prefix}/users",       tags=["Users"])
    app.include_router(workouts.router,    prefix=f"{prefix}/workouts",    tags=["Workouts"])
    app.include_router(analytics.router,   prefix=f"{prefix}/analytics",   tags=["Analytics"])
    app.include_router(social.router,      prefix=f"{prefix}/social",      tags=["Social"])
    app.include_router(challenges.router,  prefix=f"{prefix}/challenges",  tags=["Challenges"])
    app.include_router(ai_coaching.router, prefix=f"{prefix}/ai",          tags=["AI Coaching"])
    app.include_router(payments.router,    prefix=f"{prefix}/payments",    tags=["Payments"])
    app.include_router(sync.router,        prefix=f"{prefix}/sync",        tags=["Sync"])
    app.include_router(admin.router,       prefix=f"{prefix}/admin",       tags=["Admin"])

    @app.get("/health")
    async def health_check():
        return {"status": "healthy", "version": "1.0.0"}

    return app


app = create_app()
