#!/usr/bin/env python3
"""Runner Up seed data — demo users, workouts, challenges, achievements."""
import asyncio, uuid, random
from datetime import datetime, timedelta
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'backend'))
from sqlalchemy.ext.asyncio import create_async_engine, async_sessionmaker, AsyncSession
from app.core.config import settings
from app.core.security import hash_password
from app.models.models import Base, User, Workout, Challenge, Achievement, SubscriptionTier, WorkoutStatus, SocialVisibility, ActivityType

engine = create_async_engine(settings.DATABASE_URL)
Session = async_sessionmaker(bind=engine, class_=AsyncSession, expire_on_commit=False)

async def seed():
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    async with Session() as db:
        print("Seeding Runner Up...")

        achievements_data = [
            ("first_workout","First Steps","Complete your first workout","🏃","milestone"),
            ("distance_5k","5K Club","Run 5km in a workout","🎽","distance"),
            ("distance_10k","10K Finisher","Run 10km in a workout","🏅","distance"),
            ("distance_half_marathon","Half Hero","Run 21.1km","🥈","distance"),
            ("distance_marathon","Marathon Legend","Run 42.2km","🏆","distance"),
            ("total_100k","Century Club","Run 100km total","💯","lifetime"),
            ("total_1000k","Thousand Miles","Run 1000km total","🌍","lifetime"),
            ("workouts_10","Getting Started","Complete 10 workouts","⚡","consistency"),
            ("workouts_50","Dedicated Athlete","Complete 50 workouts","🔥","consistency"),
            ("workouts_100","Century Athlete","Complete 100 workouts","💎","consistency"),
            ("sub_5_pace","Speed Demon","Run faster than 5:00/km","💨","performance"),
            ("sub_4_pace","Elite Runner","Run faster than 4:00/km","⚡","performance"),
        ]
        for key, title, desc, icon, cat in achievements_data:
            db.add(Achievement(id=uuid.uuid4(), key=key, title=title, description=desc, icon=icon, category=cat))

        demo = User(id=uuid.uuid4(), email="demo@runnerup.app", username="runnerup_demo",
                    hashed_password=hash_password("demo123456"), display_name="Alex Rivera",
                    bio="Runner, cyclist, HIIT enthusiast 🏃", age=28, weight_kg=72.0, height_cm=178.0,
                    gdpr_consent=True, gdpr_consent_date=datetime.utcnow(), ad_consent=True,
                    subscription_tier=SubscriptionTier.FREE, is_active=True, is_verified=True,
                    total_workouts=47, total_distance_km=384.2, total_calories=32840, vo2max_estimate=52.4)
        pro = User(id=uuid.uuid4(), email="pro@runnerup.app", username="runnerup_pro",
                   hashed_password=hash_password("pro123456"), display_name="Kim Lee",
                   bio="Marathon runner. Sub-3:30 goal. 🏆", age=32, weight_kg=65.0, height_cm=172.0,
                   gdpr_consent=True, gdpr_consent_date=datetime.utcnow(), ad_consent=False,
                   subscription_tier=SubscriptionTier.PRO_YEARLY, is_active=True, is_verified=True,
                   total_workouts=128, total_distance_km=1240.5, total_calories=89500, vo2max_estimate=58.2)
        db.add(demo); db.add(pro)
        await db.flush()

        workouts_data = [
            ("running",10.2,3134,5.07,487,142,"Morning Run"),
            ("running",5.1,1620,5.17,248,138,"Easy Jog"),
            ("running",15.0,4800,5.20,720,148,"Long Run"),
            ("walking",5.8,3480,None,198,108,"Evening Walk"),
            ("hiit",0.0,2100,None,320,165,"Interval Training"),
            ("cycling",42.1,6502,None,890,138,"Sunday Ride"),
            ("running",8.0,2534,5.14,390,144,"Tempo Run"),
            ("hiking",12.4,7200,None,650,128,"Trail Hike"),
            ("running",21.1,6840,5.24,980,152,"Half Marathon"),
            ("gym_cardio",0.0,3600,None,420,145,"Cardio Session"),
        ]
        for i,(act,dist,dur,pace,cals,hr,title) in enumerate(workouts_data):
            started=datetime.utcnow()-timedelta(days=i*2+random.randint(0,1),hours=random.randint(5,9))
            db.add(Workout(id=uuid.uuid4(),user_id=demo.id,activity_type=act,status=WorkoutStatus.COMPLETED,title=title,distance_km=dist,duration_seconds=dur,avg_pace_min_per_km=pace,calories=cals,elevation_gain_m=round(random.uniform(10,200),1),avg_heart_rate=hr,max_heart_rate=hr+random.randint(10,25),visibility=SocialVisibility.PUBLIC,started_at=started,ended_at=started+timedelta(seconds=dur),ai_summary=f"Solid {act} session! Consistent effort throughout.",training_load=round((dur/60)*(hr/170),1),local_id=f"seed_{uuid.uuid4().hex[:8]}",synced_at=datetime.utcnow()))

        now=datetime.utcnow(); ms=now.replace(day=1,hour=0,minute=0,second=0,microsecond=0); me=(ms+timedelta(days=32)).replace(day=1)-timedelta(seconds=1)
        for ch in [dict(title="Monthly Running",description="Run 100km this month",activity_type="running",goal_type="distance_km",goal_value=100,badge_icon="🏃",badge_color="#00D46A"),
                   dict(title="HIIT Warriors",description="Complete 20 HIIT sessions",activity_type="hiit",goal_type="workouts_count",goal_value=20,badge_icon="⚡",badge_color="#EF4444"),
                   dict(title="Elevation Explorer",description="Gain 5000m elevation",activity_type=None,goal_type="distance_km",goal_value=5000,badge_icon="⛰️",badge_color="#4FACFE")]:
            db.add(Challenge(id=uuid.uuid4(),starts_at=ms,ends_at=me,is_active=True,**ch))

        await db.commit()
        print(f"✅ Seeded! Achievements:{len(achievements_data)}, Workouts:{len(workouts_data)}, Challenges:3")
        print("   demo@runnerup.app / demo123456 (Free)")
        print("   pro@runnerup.app  / pro123456  (Pro Yearly)")

if __name__=="__main__":
    asyncio.run(seed())
