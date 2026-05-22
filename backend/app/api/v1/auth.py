"""
FitFlow Authentication API
Handles: email/password, Google OAuth, Apple OAuth, JWT tokens
"""

from datetime import datetime, timedelta
from typing import Optional
import hashlib
import secrets

from fastapi import APIRouter, Depends, HTTPException, Request, status
from fastapi.security import OAuth2PasswordRequestForm
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from pydantic import BaseModel, EmailStr
import httpx
from google.oauth2 import id_token
from google.auth.transport import requests as google_requests

from app.core.config import settings
from app.core.database import get_db
from app.core.security import (
    verify_password, hash_password, create_access_token,
    create_refresh_token, verify_token
)
from app.models.models import User, RefreshToken, SubscriptionTier

router = APIRouter()


# ─────────────────────────────────────────────
# Schemas
# ─────────────────────────────────────────────
class RegisterRequest(BaseModel):
    email: EmailStr
    password: str
    display_name: str
    gdpr_consent: bool
    ad_consent: bool = False
    analytics_consent: bool = True


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class GoogleAuthRequest(BaseModel):
    id_token: str
    device_id: Optional[str] = None


class AppleAuthRequest(BaseModel):
    identity_token: str
    authorization_code: str
    user_info: Optional[dict] = None
    device_id: Optional[str] = None


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int
    user: dict


class RefreshRequest(BaseModel):
    refresh_token: str


# ─────────────────────────────────────────────
# Helper: Create token pair + save refresh token
# ─────────────────────────────────────────────
async def issue_tokens(user: User, db: AsyncSession, device_id: str = None) -> TokenResponse:
    access_token = create_access_token({"sub": str(user.id)})
    refresh_token = create_refresh_token()
    
    # Hash and store refresh token
    token_hash = hashlib.sha256(refresh_token.encode()).hexdigest()
    db_token = RefreshToken(
        user_id=user.id,
        token_hash=token_hash,
        device_id=device_id,
        expires_at=datetime.utcnow() + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS),
    )
    db.add(db_token)
    await db.commit()

    return TokenResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        expires_in=settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60,
        user={
            "id": str(user.id),
            "email": user.email,
            "display_name": user.display_name,
            "avatar_url": user.avatar_url,
            "subscription_tier": user.subscription_tier,
            "units_metric": user.units_metric,
        }
    )


# ─────────────────────────────────────────────
# Email/Password Registration
# ─────────────────────────────────────────────
@router.post("/register", response_model=TokenResponse, status_code=status.HTTP_201_CREATED)
async def register(payload: RegisterRequest, db: AsyncSession = Depends(get_db)):
    if not payload.gdpr_consent:
        raise HTTPException(400, "GDPR consent required")
    
    # Check duplicate
    result = await db.execute(select(User).where(User.email == payload.email))
    if result.scalar_one_or_none():
        raise HTTPException(409, "Email already registered")

    user = User(
        email=payload.email,
        hashed_password=hash_password(payload.password),
        display_name=payload.display_name,
        gdpr_consent=True,
        gdpr_consent_date=datetime.utcnow(),
        ad_consent=payload.ad_consent,
        analytics_consent=payload.analytics_consent,
        subscription_tier=SubscriptionTier.FREE,
    )
    db.add(user)
    await db.commit()
    await db.refresh(user)

    return await issue_tokens(user, db)


# ─────────────────────────────────────────────
# Email/Password Login
# ─────────────────────────────────────────────
@router.post("/login", response_model=TokenResponse)
async def login(payload: LoginRequest, db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(User).where(User.email == payload.email))
    user = result.scalar_one_or_none()

    if not user or not user.hashed_password or not verify_password(payload.password, user.hashed_password):
        raise HTTPException(401, "Invalid credentials")

    if not user.is_active:
        raise HTTPException(403, "Account disabled")

    user.last_active_at = datetime.utcnow()
    await db.commit()

    return await issue_tokens(user, db)


# ─────────────────────────────────────────────
# Google OAuth
# ─────────────────────────────────────────────
@router.post("/google", response_model=TokenResponse)
async def google_auth(payload: GoogleAuthRequest, db: AsyncSession = Depends(get_db)):
    try:
        id_info = id_token.verify_oauth2_token(
            payload.id_token,
            google_requests.Request(),
            settings.GOOGLE_CLIENT_ID
        )
    except Exception:
        raise HTTPException(401, "Invalid Google token")

    google_id = id_info["sub"]
    email = id_info.get("email")

    # Find by Google ID or email
    result = await db.execute(
        select(User).where(
            (User.google_id == google_id) | (User.email == email)
        )
    )
    user = result.scalar_one_or_none()

    if not user:
        # Create new user
        user = User(
            email=email,
            google_id=google_id,
            display_name=id_info.get("name"),
            avatar_url=id_info.get("picture"),
            is_verified=True,
            gdpr_consent=True,
            gdpr_consent_date=datetime.utcnow(),
            subscription_tier=SubscriptionTier.FREE,
        )
        db.add(user)
    else:
        user.google_id = google_id
        user.last_active_at = datetime.utcnow()

    await db.commit()
    await db.refresh(user)
    return await issue_tokens(user, db, payload.device_id)


# ─────────────────────────────────────────────
# Apple OAuth
# ─────────────────────────────────────────────
@router.post("/apple", response_model=TokenResponse)
async def apple_auth(payload: AppleAuthRequest, db: AsyncSession = Depends(get_db)):
    # Verify Apple identity token (simplified - use python-jwt + Apple public keys in production)
    try:
        import jwt
        # Fetch Apple's public keys
        async with httpx.AsyncClient() as client:
            keys_resp = await client.get("https://appleid.apple.com/auth/keys")
        apple_keys = keys_resp.json()
        
        # Decode and verify (simplified)
        header = jwt.get_unverified_header(payload.identity_token)
        key = next(k for k in apple_keys["keys"] if k["kid"] == header["kid"])
        
        claims = jwt.decode(
            payload.identity_token,
            jwt.algorithms.RSAAlgorithm.from_jwk(key),
            algorithms=["RS256"],
            audience=settings.APPLE_CLIENT_ID,
        )
        apple_id = claims["sub"]
    except Exception as e:
        raise HTTPException(401, f"Invalid Apple token: {str(e)}")

    email = claims.get("email") or (payload.user_info or {}).get("email")
    
    result = await db.execute(
        select(User).where(
            (User.apple_id == apple_id) | (User.email == email)
        )
    )
    user = result.scalar_one_or_none()

    if not user:
        display_name = None
        if payload.user_info:
            name = payload.user_info.get("name", {})
            display_name = f"{name.get('firstName', '')} {name.get('lastName', '')}".strip()
        
        user = User(
            email=email,
            apple_id=apple_id,
            display_name=display_name,
            is_verified=True,
            gdpr_consent=True,
            gdpr_consent_date=datetime.utcnow(),
            subscription_tier=SubscriptionTier.FREE,
        )
        db.add(user)
    else:
        user.apple_id = apple_id

    await db.commit()
    await db.refresh(user)
    return await issue_tokens(user, db, payload.device_id)


# ─────────────────────────────────────────────
# Token Refresh
# ─────────────────────────────────────────────
@router.post("/refresh", response_model=TokenResponse)
async def refresh_token(payload: RefreshRequest, db: AsyncSession = Depends(get_db)):
    token_hash = hashlib.sha256(payload.refresh_token.encode()).hexdigest()
    
    result = await db.execute(
        select(RefreshToken).where(
            RefreshToken.token_hash == token_hash,
            RefreshToken.revoked == False,
            RefreshToken.expires_at > datetime.utcnow()
        )
    )
    db_token = result.scalar_one_or_none()
    
    if not db_token:
        raise HTTPException(401, "Invalid or expired refresh token")

    # Rotate: revoke old, issue new
    db_token.revoked = True
    await db.commit()

    result = await db.execute(select(User).where(User.id == db_token.user_id))
    user = result.scalar_one()

    return await issue_tokens(user, db, db_token.device_id)


# ─────────────────────────────────────────────
# Logout (revoke refresh token)
# ─────────────────────────────────────────────
@router.post("/logout")
async def logout(payload: RefreshRequest, db: AsyncSession = Depends(get_db)):
    token_hash = hashlib.sha256(payload.refresh_token.encode()).hexdigest()
    
    result = await db.execute(
        select(RefreshToken).where(RefreshToken.token_hash == token_hash)
    )
    db_token = result.scalar_one_or_none()
    
    if db_token:
        db_token.revoked = True
        await db.commit()

    return {"message": "Logged out successfully"}
