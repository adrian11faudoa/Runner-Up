"""Runner Up Payments API"""
import stripe
from datetime import datetime
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Request, Header
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from pydantic import BaseModel
from app.core.config import settings
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import User, Subscription, SubscriptionTier, SubscriptionStatus

router = APIRouter()
stripe.api_key = settings.STRIPE_SECRET_KEY
PRICES={SubscriptionTier.PRO_MONTHLY:settings.STRIPE_PRO_MONTHLY_PRICE_ID,SubscriptionTier.PRO_YEARLY:settings.STRIPE_PRO_YEARLY_PRICE_ID}

def _features(tier):
    base={"ad_free":False,"advanced_analytics":False,"ai_coaching":False,"heatmaps":False,"unlimited_backups":False}
    if tier in (SubscriptionTier.PRO_MONTHLY,SubscriptionTier.PRO_YEARLY): base={k:True for k in base}
    return base

class SubscribeRequest(BaseModel):
    tier: SubscriptionTier; payment_method_id: str

@router.get("/status")
async def get_status(current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    sub=(await db.execute(select(Subscription).where(Subscription.user_id==current_user.id,Subscription.status==SubscriptionStatus.ACTIVE).order_by(Subscription.created_at.desc()))).scalar_one_or_none()
    return {"tier":current_user.subscription_tier,"is_premium":current_user.subscription_tier!=SubscriptionTier.FREE,"subscription":{"id":str(sub.id),"tier":sub.tier,"status":sub.status,"current_period_end":sub.current_period_end.isoformat() if sub and sub.current_period_end else None,"cancel_at_period_end":sub.cancel_at_period_end if sub else False} if sub else None,"features":_features(current_user.subscription_tier)}

@router.post("/subscribe")
async def create_subscription(payload: SubscribeRequest, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    if payload.tier==SubscriptionTier.FREE: raise HTTPException(400,"Cannot subscribe to free tier")
    price_id=PRICES.get(payload.tier)
    if not price_id: raise HTTPException(400,"Invalid tier")
    try:
        if not current_user.stripe_customer_id:
            cust=stripe.Customer.create(email=current_user.email,name=current_user.display_name,metadata={"user_id":str(current_user.id)})
            current_user.stripe_customer_id=cust.id; await db.commit()
        stripe.PaymentMethod.attach(payload.payment_method_id,customer=current_user.stripe_customer_id)
        stripe.Customer.modify(current_user.stripe_customer_id,invoice_settings={"default_payment_method":payload.payment_method_id})
        ss=stripe.Subscription.create(customer=current_user.stripe_customer_id,items=[{"price":price_id}],expand=["latest_invoice.payment_intent"],trial_period_days=7)
        db.add(Subscription(user_id=current_user.id,tier=payload.tier,status=SubscriptionStatus.TRIALING,stripe_subscription_id=ss.id,stripe_price_id=price_id,current_period_start=datetime.fromtimestamp(ss.current_period_start),current_period_end=datetime.fromtimestamp(ss.current_period_end),trial_start=datetime.fromtimestamp(ss.trial_start) if ss.trial_start else None,trial_end=datetime.fromtimestamp(ss.trial_end) if ss.trial_end else None))
        current_user.subscription_tier=payload.tier; await db.commit()
        return {"subscription_id":ss.id,"status":ss.status}
    except stripe.error.CardError as e: raise HTTPException(402,str(e.user_message))
    except stripe.error.StripeError as e: raise HTTPException(500,str(e))

@router.post("/cancel")
async def cancel_subscription(current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    sub=(await db.execute(select(Subscription).where(Subscription.user_id==current_user.id,Subscription.status.in_([SubscriptionStatus.ACTIVE,SubscriptionStatus.TRIALING])))).scalar_one_or_none()
    if not sub: raise HTTPException(404,"No active subscription")
    try:
        stripe.Subscription.modify(sub.stripe_subscription_id,cancel_at_period_end=True)
        sub.cancel_at_period_end=True; sub.cancelled_at=datetime.utcnow(); await db.commit()
        return {"message":"Cancelled at period end","cancels_at":sub.current_period_end.isoformat() if sub.current_period_end else None}
    except stripe.error.StripeError as e: raise HTTPException(500,str(e))

@router.post("/webhook")
async def stripe_webhook(request: Request, stripe_signature: str=Header(None,alias="Stripe-Signature"), db: AsyncSession=Depends(get_db)):
    payload=await request.body()
    try: event=stripe.Webhook.construct_event(payload,stripe_signature,settings.STRIPE_WEBHOOK_SECRET)
    except Exception: raise HTTPException(400,"Invalid webhook")
    et,data=event["type"],event["data"]["object"]
    if et=="customer.subscription.updated": await _sub_updated(data,db)
    elif et=="customer.subscription.deleted": await _sub_deleted(data,db)
    return {"received":True}

async def _sub_updated(data,db):
    sub=(await db.execute(select(Subscription).where(Subscription.stripe_subscription_id==data["id"]))).scalar_one_or_none()
    if not sub: return
    sm={"active":SubscriptionStatus.ACTIVE,"canceled":SubscriptionStatus.CANCELLED,"trialing":SubscriptionStatus.TRIALING,"past_due":SubscriptionStatus.EXPIRED}
    sub.status=sm.get(data["status"],SubscriptionStatus.EXPIRED); sub.cancel_at_period_end=data.get("cancel_at_period_end",False); sub.current_period_end=datetime.fromtimestamp(data["current_period_end"])
    u=(await db.execute(select(User).where(User.id==sub.user_id))).scalar_one()
    u.subscription_tier=sub.tier if sub.status==SubscriptionStatus.ACTIVE else SubscriptionTier.FREE; await db.commit()

async def _sub_deleted(data,db):
    sub=(await db.execute(select(Subscription).where(Subscription.stripe_subscription_id==data["id"]))).scalar_one_or_none()
    if not sub: return
    sub.status=SubscriptionStatus.CANCELLED
    u=(await db.execute(select(User).where(User.id==sub.user_id))).scalar_one()
    u.subscription_tier=SubscriptionTier.FREE; await db.commit()

@router.get("/pricing")
async def get_pricing():
    return {"plans":[{"id":"free","name":"Free","price_monthly":0,"features":["Unlimited tracking","Basic analytics","GPX export","50 workouts sync","Ad-supported"]},{"id":"pro_monthly","name":"Pro Monthly","price_monthly":9.99,"stripe_price_id":settings.STRIPE_PRO_MONTHLY_PRICE_ID,"trial_days":7,"features":["Everything in Free","Ad-free","AI coaching","Advanced analytics","Unlimited backup"]},{"id":"pro_yearly","name":"Pro Yearly","price_monthly":6.67,"price_yearly":79.99,"stripe_price_id":settings.STRIPE_PRO_YEARLY_PRICE_ID,"trial_days":7,"savings_percent":33,"popular":True,"features":["Everything in Pro Monthly","Save 33%","Early access"]}]}
