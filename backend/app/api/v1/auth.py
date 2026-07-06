"""Runner Up Auth API"""
import hashlib
from datetime import datetime, timedelta
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from pydantic import BaseModel, EmailStr
from google.oauth2 import id_token
from google.auth.transport import requests as google_requests
from app.core.config import settings
from app.core.database import get_db
from app.core.security import verify_password, hash_password, create_access_token, create_refresh_token
from app.models.models import User, RefreshToken, SubscriptionTier

router = APIRouter()

class RegisterRequest(BaseModel):
    email: EmailStr; password: str; display_name: str; gdpr_consent: bool; ad_consent: bool = False

class LoginRequest(BaseModel):
    email: EmailStr; password: str

class GoogleAuthRequest(BaseModel):
    id_token: str; device_id: Optional[str] = None

class RefreshRequest(BaseModel):
    refresh_token: str

async def issue_tokens(user, db, device_id=None):
    access = create_access_token({"sub": str(user.id)})
    refresh = create_refresh_token()
    token_hash = hashlib.sha256(refresh.encode()).hexdigest()
    db.add(RefreshToken(user_id=user.id, token_hash=token_hash, device_id=device_id, expires_at=datetime.utcnow()+timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)))
    await db.commit()
    return {"access_token": access, "refresh_token": refresh, "token_type": "bearer", "expires_in": settings.ACCESS_TOKEN_EXPIRE_MINUTES*60, "user": {"id": str(user.id), "email": user.email, "display_name": user.display_name, "subscription_tier": user.subscription_tier, "units_metric": user.units_metric}}

@router.post("/register", status_code=201)
async def register(payload: RegisterRequest, db: AsyncSession = Depends(get_db)):
    if not payload.gdpr_consent: raise HTTPException(400, "GDPR consent required")
    if (await db.execute(select(User).where(User.email==payload.email))).scalar_one_or_none():
        raise HTTPException(409, "Email already registered")
    user = User(email=payload.email, hashed_password=hash_password(payload.password), display_name=payload.display_name, gdpr_consent=True, gdpr_consent_date=datetime.utcnow(), ad_consent=payload.ad_consent, subscription_tier=SubscriptionTier.FREE)
    db.add(user); await db.commit(); await db.refresh(user)
    return await issue_tokens(user, db)

@router.post("/login")
async def login(payload: LoginRequest, db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(User).where(User.email==payload.email))
    user = result.scalar_one_or_none()
    if not user or not user.hashed_password or not verify_password(payload.password, user.hashed_password): raise HTTPException(401, "Invalid credentials")
    if not user.is_active: raise HTTPException(403, "Account disabled")
    user.last_active_at = datetime.utcnow(); await db.commit()
    return await issue_tokens(user, db)

@router.post("/google")
async def google_auth(payload: GoogleAuthRequest, db: AsyncSession = Depends(get_db)):
    try:
        id_info = id_token.verify_oauth2_token(payload.id_token, google_requests.Request(), settings.GOOGLE_CLIENT_ID)
    except Exception: raise HTTPException(401, "Invalid Google token")
    google_id, email = id_info["sub"], id_info.get("email")
    result = await db.execute(select(User).where((User.google_id==google_id)|(User.email==email)))
    user = result.scalar_one_or_none()
    if not user:
        user = User(email=email, google_id=google_id, display_name=id_info.get("name"), avatar_url=id_info.get("picture"), is_verified=True, gdpr_consent=True, gdpr_consent_date=datetime.utcnow(), subscription_tier=SubscriptionTier.FREE)
        db.add(user)
    else: user.google_id = google_id
    await db.commit(); await db.refresh(user)
    return await issue_tokens(user, db, payload.device_id)

@router.post("/refresh")
async def refresh_token(payload: RefreshRequest, db: AsyncSession = Depends(get_db)):
    token_hash = hashlib.sha256(payload.refresh_token.encode()).hexdigest()
    result = await db.execute(select(RefreshToken).where(RefreshToken.token_hash==token_hash, RefreshToken.revoked==False, RefreshToken.expires_at>datetime.utcnow()))
    db_token = result.scalar_one_or_none()
    if not db_token: raise HTTPException(401, "Invalid or expired refresh token")
    db_token.revoked = True; await db.commit()
    user = (await db.execute(select(User).where(User.id==db_token.user_id))).scalar_one()
    return await issue_tokens(user, db, db_token.device_id)

@router.post("/logout")
async def logout(payload: RefreshRequest, db: AsyncSession = Depends(get_db)):
    token_hash = hashlib.sha256(payload.refresh_token.encode()).hexdigest()
    result = await db.execute(select(RefreshToken).where(RefreshToken.token_hash==token_hash))
    db_token = result.scalar_one_or_none()
    if db_token: db_token.revoked = True; await db.commit()
    return {"message": "Logged out"}
