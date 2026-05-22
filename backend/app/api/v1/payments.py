"""
FitFlow Payments API
Stripe subscription management + webhook handler
"""

from datetime import datetime
from typing import Optional
import stripe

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

TIER_PRICE_MAP = {
    SubscriptionTier.PRO_MONTHLY: settings.STRIPE_PRO_MONTHLY_PRICE_ID,
    SubscriptionTier.PRO_YEARLY: settings.STRIPE_PRO_YEARLY_PRICE_ID,
}


# ─────────────────────────────────────────────
# Schemas
# ─────────────────────────────────────────────
class SubscribeRequest(BaseModel):
    tier: SubscriptionTier
    payment_method_id: str  # From Stripe.js on frontend


class PortalRequest(BaseModel):
    return_url: str = "https://fitflow.app/settings/subscription"


# ─────────────────────────────────────────────
# Get Subscription Status
# ─────────────────────────────────────────────
@router.get("/status")
async def get_subscription_status(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(Subscription).where(
            Subscription.user_id == current_user.id,
            Subscription.status == SubscriptionStatus.ACTIVE,
        ).order_by(Subscription.created_at.desc())
    )
    active_sub = result.scalar_one_or_none()

    return {
        "tier": current_user.subscription_tier,
        "is_premium": current_user.subscription_tier != SubscriptionTier.FREE,
        "subscription": {
            "id": str(active_sub.id) if active_sub else None,
            "tier": active_sub.tier if active_sub else None,
            "status": active_sub.status if active_sub else None,
            "current_period_end": active_sub.current_period_end if active_sub else None,
            "cancel_at_period_end": active_sub.cancel_at_period_end if active_sub else False,
        } if active_sub else None,
        "features": _get_feature_list(current_user.subscription_tier),
    }


def _get_feature_list(tier: SubscriptionTier) -> dict:
    base = {
        "ad_free": False,
        "advanced_analytics": False,
        "ai_coaching": False,
        "advanced_maps": False,
        "unlimited_backups": False,
        "exclusive_plans": False,
        "heatmaps": False,
        "export_gpx": True,
        "export_csv": True,
        "cloud_sync": True,
        "max_workouts_history": 50,
    }
    if tier in (SubscriptionTier.PRO_MONTHLY, SubscriptionTier.PRO_YEARLY):
        base.update({
            "ad_free": True,
            "advanced_analytics": True,
            "ai_coaching": True,
            "advanced_maps": True,
            "unlimited_backups": True,
            "exclusive_plans": True,
            "heatmaps": True,
            "max_workouts_history": -1,  # unlimited
        })
    return base


# ─────────────────────────────────────────────
# Create Subscription
# ─────────────────────────────────────────────
@router.post("/subscribe")
async def create_subscription(
    payload: SubscribeRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    if payload.tier == SubscriptionTier.FREE:
        raise HTTPException(400, "Cannot subscribe to free tier")

    price_id = TIER_PRICE_MAP.get(payload.tier)
    if not price_id:
        raise HTTPException(400, "Invalid subscription tier")

    try:
        # Get or create Stripe customer
        if current_user.stripe_customer_id:
            customer_id = current_user.stripe_customer_id
        else:
            customer = stripe.Customer.create(
                email=current_user.email,
                name=current_user.display_name,
                metadata={"user_id": str(current_user.id)},
            )
            customer_id = customer.id
            current_user.stripe_customer_id = customer_id
            await db.commit()

        # Attach payment method
        stripe.PaymentMethod.attach(payload.payment_method_id, customer=customer_id)
        stripe.Customer.modify(
            customer_id,
            invoice_settings={"default_payment_method": payload.payment_method_id},
        )

        # Create subscription
        stripe_sub = stripe.Subscription.create(
            customer=customer_id,
            items=[{"price": price_id}],
            expand=["latest_invoice.payment_intent"],
            trial_period_days=7,  # 7-day free trial
            metadata={"user_id": str(current_user.id)},
        )

        # Save to DB
        sub = Subscription(
            user_id=current_user.id,
            tier=payload.tier,
            status=SubscriptionStatus.TRIALING,
            stripe_subscription_id=stripe_sub.id,
            stripe_price_id=price_id,
            current_period_start=datetime.fromtimestamp(stripe_sub.current_period_start),
            current_period_end=datetime.fromtimestamp(stripe_sub.current_period_end),
            trial_start=datetime.fromtimestamp(stripe_sub.trial_start) if stripe_sub.trial_start else None,
            trial_end=datetime.fromtimestamp(stripe_sub.trial_end) if stripe_sub.trial_end else None,
        )
        db.add(sub)
        current_user.subscription_tier = payload.tier
        await db.commit()

        return {
            "subscription_id": stripe_sub.id,
            "status": stripe_sub.status,
            "client_secret": stripe_sub.latest_invoice.payment_intent.client_secret
            if hasattr(stripe_sub.latest_invoice, "payment_intent") else None,
            "trial_end": datetime.fromtimestamp(stripe_sub.trial_end).isoformat() if stripe_sub.trial_end else None,
        }

    except stripe.error.CardError as e:
        raise HTTPException(402, str(e.user_message))
    except stripe.error.StripeError as e:
        raise HTTPException(500, f"Payment processing error: {str(e)}")


# ─────────────────────────────────────────────
# Cancel Subscription
# ─────────────────────────────────────────────
@router.post("/cancel")
async def cancel_subscription(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(Subscription).where(
            Subscription.user_id == current_user.id,
            Subscription.status.in_([SubscriptionStatus.ACTIVE, SubscriptionStatus.TRIALING]),
        )
    )
    sub = result.scalar_one_or_none()
    if not sub:
        raise HTTPException(404, "No active subscription found")

    try:
        # Cancel at period end (not immediately)
        stripe.Subscription.modify(sub.stripe_subscription_id, cancel_at_period_end=True)
        sub.cancel_at_period_end = True
        sub.cancelled_at = datetime.utcnow()
        await db.commit()

        return {
            "message": "Subscription will be cancelled at period end",
            "cancels_at": sub.current_period_end.isoformat() if sub.current_period_end else None,
        }
    except stripe.error.StripeError as e:
        raise HTTPException(500, str(e))


# ─────────────────────────────────────────────
# Customer Portal (Stripe-hosted)
# ─────────────────────────────────────────────
@router.post("/portal")
async def create_portal_session(
    payload: PortalRequest,
    current_user: User = Depends(get_current_user),
):
    if not current_user.stripe_customer_id:
        raise HTTPException(404, "No billing account found")

    session = stripe.billing_portal.Session.create(
        customer=current_user.stripe_customer_id,
        return_url=payload.return_url,
    )
    return {"url": session.url}


# ─────────────────────────────────────────────
# Stripe Webhook
# ─────────────────────────────────────────────
@router.post("/webhook")
async def stripe_webhook(
    request: Request,
    stripe_signature: str = Header(None, alias="Stripe-Signature"),
    db: AsyncSession = Depends(get_db),
):
    payload = await request.body()

    try:
        event = stripe.Webhook.construct_event(
            payload, stripe_signature, settings.STRIPE_WEBHOOK_SECRET
        )
    except ValueError:
        raise HTTPException(400, "Invalid payload")
    except stripe.error.SignatureVerificationError:
        raise HTTPException(400, "Invalid signature")

    event_type = event["type"]
    data = event["data"]["object"]

    if event_type == "customer.subscription.updated":
        await _handle_subscription_updated(data, db)
    elif event_type == "customer.subscription.deleted":
        await _handle_subscription_deleted(data, db)
    elif event_type == "invoice.payment_succeeded":
        await _handle_payment_succeeded(data, db)
    elif event_type == "invoice.payment_failed":
        await _handle_payment_failed(data, db)

    return {"received": True}


async def _handle_subscription_updated(data: dict, db: AsyncSession):
    result = await db.execute(
        select(Subscription).where(Subscription.stripe_subscription_id == data["id"])
    )
    sub = result.scalar_one_or_none()
    if not sub:
        return

    status_map = {
        "active": SubscriptionStatus.ACTIVE,
        "canceled": SubscriptionStatus.CANCELLED,
        "trialing": SubscriptionStatus.TRIALING,
        "past_due": SubscriptionStatus.EXPIRED,
    }
    sub.status = status_map.get(data["status"], SubscriptionStatus.EXPIRED)
    sub.cancel_at_period_end = data.get("cancel_at_period_end", False)
    sub.current_period_end = datetime.fromtimestamp(data["current_period_end"])

    # Update user tier
    result2 = await db.execute(select(User).where(User.id == sub.user_id))
    user = result2.scalar_one()
    if sub.status == SubscriptionStatus.ACTIVE:
        user.subscription_tier = sub.tier
    else:
        user.subscription_tier = SubscriptionTier.FREE

    await db.commit()


async def _handle_subscription_deleted(data: dict, db: AsyncSession):
    result = await db.execute(
        select(Subscription).where(Subscription.stripe_subscription_id == data["id"])
    )
    sub = result.scalar_one_or_none()
    if not sub:
        return

    sub.status = SubscriptionStatus.CANCELLED
    result2 = await db.execute(select(User).where(User.id == sub.user_id))
    user = result2.scalar_one()
    user.subscription_tier = SubscriptionTier.FREE
    await db.commit()


async def _handle_payment_succeeded(data: dict, db: AsyncSession):
    # Log successful payment, send receipt email via Celery task
    pass


async def _handle_payment_failed(data: dict, db: AsyncSession):
    # Send payment failure notification
    pass


# ─────────────────────────────────────────────
# Pricing Info (public endpoint)
# ─────────────────────────────────────────────
@router.get("/pricing")
async def get_pricing():
    return {
        "plans": [
            {
                "id": "free",
                "name": "Free",
                "price_monthly": 0,
                "price_yearly": 0,
                "features": [
                    "Track unlimited activities",
                    "Basic analytics",
                    "GPX/CSV export",
                    "Cloud sync (50 workouts)",
                    "Social feed",
                    "Ad-supported",
                ],
            },
            {
                "id": "pro_monthly",
                "name": "Pro Monthly",
                "price_monthly": 9.99,
                "price_yearly": None,
                "stripe_price_id": settings.STRIPE_PRO_MONTHLY_PRICE_ID,
                "trial_days": 7,
                "features": [
                    "Everything in Free",
                    "Ad-free experience",
                    "Advanced analytics & charts",
                    "AI coaching & training plans",
                    "Heatmaps",
                    "Unlimited cloud backup",
                    "Advanced maps & route analysis",
                    "Exclusive training plans",
                    "Priority support",
                ],
            },
            {
                "id": "pro_yearly",
                "name": "Pro Yearly",
                "price_monthly": 6.67,
                "price_yearly": 79.99,
                "stripe_price_id": settings.STRIPE_PRO_YEARLY_PRICE_ID,
                "trial_days": 7,
                "savings_percent": 33,
                "popular": True,
                "features": [
                    "Everything in Pro Monthly",
                    "Save 33% vs monthly",
                    "Early access to new features",
                ],
            },
        ]
    }
