#!/usr/bin/env python3
"""
FitFlow Seed Data
Populates database with demo users, workouts, challenges, and achievements
Run: python scripts/seed_data.py
"""

import asyncio
import uuid
from datetime import datetime, timedelta
import random

from sqlalchemy.ext.asyncio import create_async_engine, async_sessionmaker, AsyncSession

from app.core.config import settings
from app.core.security import hash_password
from app.models.models import (
    Base, User, Workout, Challenge, Achievement,
    SubscriptionTier, WorkoutStatus, SocialVisibility, ActivityType
)


engine = create_async_engine(settings.DATABASE_URL)
AsyncSessionLocal = async_sessionmaker(bind=engine, class_=AsyncSession, expire_on_commit=False)


async def seed():
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    async with AsyncSessionLocal() as db:
        print("🌱 Seeding FitFlow database...")

        # ── Achievements ──────────────────────────────────────
        achievements_data = [
            ("first_workout",         "First Steps",          "Complete your first workout",             "🏃", "milestone"),
            ("distance_5k",           "5K Club",              "Run 5 kilometers in one workout",         "🎽", "distance"),
            ("distance_10k",          "10K Finisher",         "Run 10 kilometers in one workout",        "🏅", "distance"),
            ("distance_half_marathon","Half Marathon Hero",   "Complete a half marathon distance",       "🥈", "distance"),
            ("distance_marathon",     "Marathon Legend",      "Complete a full marathon distance",       "🏆", "distance"),
            ("total_100k",            "Century Club",         "Run 100km total",                         "💯", "lifetime"),
            ("total_1000k",           "Thousand Miles",       "Run 1000km total",                        "🌍", "lifetime"),
            ("workouts_10",           "Getting Started",      "Complete 10 workouts",                    "⚡", "consistency"),
            ("workouts_50",           "Dedicated Athlete",    "Complete 50 workouts",                    "🔥", "consistency"),
            ("workouts_100",          "Century Athlete",      "Complete 100 workouts",                   "💎", "consistency"),
            ("sub_5_pace",            "Speed Demon",          "Run faster than 5:00 /km",                "💨", "performance"),
            ("sub_4_pace",            "Elite Runner",         "Run faster than 4:00 /km",                "⚡", "performance"),
            ("streak_7",              "Week Warrior",         "7-day workout streak",                    "🔥", "streak"),
            ("streak_30",             "Monthly Machine",      "30-day workout streak",                   "🌟", "streak"),
            ("elevation_1000",        "Mountain Goat",        "Gain 1000m elevation in one workout",     "⛰️",  "elevation"),
        ]
        for key, title, desc, icon, cat in achievements_data:
            ach = Achievement(
                id=uuid.uuid4(),
                key=key,
                title=title,
                description=desc,
                icon=icon,
                category=cat,
            )
            db.add(ach)

        # ── Demo Users ────────────────────────────────────────
        demo_user = User(
            id=uuid.uuid4(),
            email="demo@fitflow.app",
            username="fitflow_demo",
            hashed_password=hash_password("demo123456"),
            display_name="Alex Rivera",
            bio="Runner, cyclist, and HIIT enthusiast. Always chasing that next PR 🏃",
            age=28,
            weight_kg=72,
            height_cm=178,
            gender="male",
            gdpr_consent=True,
            gdpr_consent_date=datetime.utcnow(),
            ad_consent=True,
            analytics_consent=True,
            subscription_tier=SubscriptionTier.FREE,
            is_active=True,
            is_verified=True,
            total_workouts=47,
            total_distance_km=384.2,
            total_calories=32840,
            vo2max_estimate=52.4,
        )
        db.add(demo_user)

        pro_user = User(
            id=uuid.uuid4(),
            email="pro@fitflow.app",
            username="fitflow_pro",
            hashed_password=hash_password("pro123456"),
            display_name="Kim Lee",
            bio="Marathon runner. Sub-3:30 goal. FitFlow Pro member.",
            age=32,
            weight_kg=65,
            height_cm=172,
            gender="female",
            gdpr_consent=True,
            gdpr_consent_date=datetime.utcnow(),
            ad_consent=False,
            analytics_consent=True,
            subscription_tier=SubscriptionTier.PRO_YEARLY,
            is_active=True,
            is_verified=True,
            total_workouts=128,
            total_distance_km=1240.5,
            total_calories=89500,
            vo2max_estimate=58.2,
        )
        db.add(pro_user)

        await db.flush()  # Get IDs

        # ── Sample Workouts for demo user ─────────────────────
        activity_templates = [
            ("running", 10.2, 3134, 5.07, 487, 142),
            ("running", 5.1, 1620, 5.17, 248, 138),
            ("running", 15.0, 4800, 5.20, 720, 148),
            ("walking", 5.8, 3480, None, 198, 108),
            ("hiit", 0, 2100, None, 320, 165),
            ("cycling", 42.1, 6502, None, 890, 138),
            ("running", 8.0, 2534, 5.14, 390, 144),
            ("hiking", 12.4, 7200, None, 650, 128),
            ("running", 21.1, 6840, 5.24, 980, 152),
            ("gym_cardio", 0, 3600, None, 420, 145),
        ]

        for i, (act, dist, dur, pace, cals, hr) in enumerate(activity_templates):
            days_ago = i * 2 + random.randint(0, 1)
            started = datetime.utcnow() - timedelta(days=days_ago, hours=random.randint(5, 9))

            speed = (dist / (dur / 3600)) if dist > 0 and dur > 0 else None

            w = Workout(
                id=uuid.uuid4(),
                user_id=demo_user.id,
                activity_type=act,
                status=WorkoutStatus.COMPLETED,
                title=_workout_title(act, i),
                distance_km=dist,
                duration_seconds=dur,
                avg_pace_min_per_km=pace,
                avg_speed_kmh=round(speed, 1) if speed else None,
                calories=cals,
                elevation_gain_m=random.uniform(10, 200),
                avg_heart_rate=hr,
                max_heart_rate=hr + random.randint(10, 25),
                steps=int(dist * 1250) if dist > 0 else random.randint(3000, 8000),
                visibility=SocialVisibility.PUBLIC,
                started_at=started,
                ended_at=started + timedelta(seconds=dur),
                ai_summary=_ai_summary(act, dist, dur),
                training_load=round((dur / 60) * (hr / 170), 1),
                start_lat=31.7619 + random.uniform(-0.05, 0.05),
                start_lng=-106.4850 + random.uniform(-0.05, 0.05),
                local_id=f"local_{uuid.uuid4().hex[:8]}",
                synced_at=datetime.utcnow(),
            )
            db.add(w)

        # ── Active Challenges ─────────────────────────────────
        now = datetime.utcnow()
        month_start = now.replace(day=1, hour=0, minute=0, second=0)
        month_end = (month_start + timedelta(days=32)).replace(day=1) - timedelta(seconds=1)

        challenges = [
            Challenge(
                id=uuid.uuid4(),
                title="May Running Month",
                description="Run 100km throughout May. Every step counts!",
                activity_type="running",
                goal_type="distance_km",
                goal_value=100,
                starts_at=month_start,
                ends_at=month_end,
                is_active=True,
                badge_icon="🏃",
                badge_color="#00D46A",
            ),
            Challenge(
                id=uuid.uuid4(),
                title="HIIT Warriors",
                description="Complete 20 HIIT sessions this month. Push your limits!",
                activity_type="hiit",
                goal_type="workouts_count",
                goal_value=20,
                starts_at=month_start,
                ends_at=month_end,
                is_active=True,
                badge_icon="⚡",
                badge_color="#EF4444",
            ),
            Challenge(
                id=uuid.uuid4(),
                title="5K Every Day",
                description="Complete a 5km run every day for 2 weeks.",
                activity_type="running",
                goal_type="workouts_count",
                goal_value=14,
                starts_at=now - timedelta(days=5),
                ends_at=now + timedelta(days=9),
                is_active=True,
                badge_icon="🔥",
                badge_color="#F59E0B",
            ),
            Challenge(
                id=uuid.uuid4(),
                title="Elevation Explorer",
                description="Gain 5000m elevation in May through any activity.",
                goal_type="distance_km",
                goal_value=5000,
                starts_at=month_start,
                ends_at=month_end,
                is_active=True,
                badge_icon="⛰️",
                badge_color="#4FACFE",
            ),
        ]
        for c in challenges:
            db.add(c)

        await db.commit()
        print("✅ Seed complete!")
        print(f"   Demo user:  demo@fitflow.app  /  demo123456")
        print(f"   Pro user:   pro@fitflow.app   /  pro123456")
        print(f"   Challenges: {len(challenges)} active")
        print(f"   Achievements: {len(achievements_data)} defined")


def _workout_title(activity: str, index: int) -> str:
    titles = {
        "running": ["Morning Run", "Tempo Run", "Long Run", "Easy Jog", "Speed Work", "Evening Run"],
        "walking": ["Evening Walk", "Lunch Walk", "Nature Walk"],
        "cycling": ["Sunday Ride", "Commute Ride", "Trail Ride"],
        "hiit": ["Interval Training", "Tabata Session", "Circuit Workout"],
        "hiking": ["Trail Hike", "Mountain Trek"],
        "gym_cardio": ["Cardio Session", "Treadmill Workout"],
    }
    options = titles.get(activity, ["Workout"])
    return options[index % len(options)]


def _ai_summary(activity: str, distance: float, duration: int) -> str:
    if activity == "running" and distance > 0:
        pace = (duration / 60) / distance
        return f"Solid run covering {distance:.1f}km at {pace:.1f} min/km average pace. Consistent effort with good cardiovascular conditioning."
    elif activity == "hiit":
        return "High-intensity session with excellent calorie burn. Heart rate zones show good anaerobic work."
    elif activity == "cycling":
        return f"Strong {distance:.0f}km ride with good average power output. Great aerobic base-building session."
    return "Great workout! Consistent effort throughout the session."


if __name__ == "__main__":
    asyncio.run(seed())
