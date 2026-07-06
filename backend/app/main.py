from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.gzip import GZipMiddleware
from fastapi.responses import ORJSONResponse
from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.util import get_remote_address
from app.core.config import settings
from app.core.database import engine, Base
from app.middleware.logging import LoggingMiddleware, configure_logging

@asynccontextmanager
async def lifespan(app: FastAPI):
    configure_logging()
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    yield
    await engine.dispose()

limiter = Limiter(key_func=get_remote_address)

def create_app() -> FastAPI:
    app = FastAPI(title="Runner Up API", version="1.0.0", docs_url="/docs" if settings.DEBUG else None, redoc_url="/redoc" if settings.DEBUG else None, default_response_class=ORJSONResponse, lifespan=lifespan)
    app.add_middleware(CORSMiddleware, allow_origins=settings.ALLOWED_ORIGINS, allow_credentials=True, allow_methods=["*"], allow_headers=["*"])
    app.add_middleware(GZipMiddleware, minimum_size=1000)
    app.add_middleware(LoggingMiddleware)
    app.state.limiter = limiter
    app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

    from app.api.v1 import auth, users, workouts, analytics, social, challenges, ai_coaching, payments, sync, admin
    from app.services.storage import storage_router
    p = "/v1"
    app.include_router(auth.router,        prefix=f"{p}/auth",        tags=["Auth"])
    app.include_router(users.router,       prefix=f"{p}/users",       tags=["Users"])
    app.include_router(workouts.router,    prefix=f"{p}/workouts",    tags=["Workouts"])
    app.include_router(analytics.router,   prefix=f"{p}/analytics",   tags=["Analytics"])
    app.include_router(social.router,      prefix=f"{p}/social",      tags=["Social"])
    app.include_router(challenges.router,  prefix=f"{p}/challenges",  tags=["Challenges"])
    app.include_router(ai_coaching.router, prefix=f"{p}/ai",          tags=["AI"])
    app.include_router(payments.router,    prefix=f"{p}/payments",    tags=["Payments"])
    app.include_router(sync.router,        prefix=f"{p}/sync",        tags=["Sync"])
    app.include_router(admin.router,       prefix=f"{p}/admin",       tags=["Admin"])
    app.include_router(storage_router,     prefix=f"{p}/storage",     tags=["Storage"])

    @app.get("/health")
    async def health(): return {"status": "healthy", "version": "1.0.0"}
    return app

app = create_app()
