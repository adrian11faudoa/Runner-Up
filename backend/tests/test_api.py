"""
FitFlow Backend Tests
pytest + httpx async test suite
"""

import pytest
import pytest_asyncio
from httpx import AsyncClient, ASGITransport
from sqlalchemy.ext.asyncio import create_async_engine, async_sessionmaker, AsyncSession
from sqlalchemy.pool import NullPool

from app.main import app
from app.core.database import get_db, Base
from app.core.security import hash_password
from app.models.models import User, Workout, SubscriptionTier, WorkoutStatus

TEST_DATABASE_URL = "postgresql+asyncpg://fitflow:test_password@localhost:5432/fitflow_test"

engine_test = create_async_engine(TEST_DATABASE_URL, poolclass=NullPool)
AsyncTestSession = async_sessionmaker(
    bind=engine_test, class_=AsyncSession, expire_on_commit=False
)


async def override_get_db():
    async with AsyncTestSession() as session:
        yield session


app.dependency_overrides[get_db] = override_get_db


@pytest_asyncio.fixture(scope="session", autouse=True)
async def setup_db():
    async with engine_test.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    yield
    async with engine_test.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)


@pytest_asyncio.fixture
async def client():
    async with AsyncClient(
        transport=ASGITransport(app=app),
        base_url="http://test"
    ) as ac:
        yield ac


@pytest_asyncio.fixture
async def db_session():
    async with AsyncTestSession() as session:
        yield session


@pytest_asyncio.fixture
async def test_user(db_session: AsyncSession):
    user = User(
        email="test@fitflow.app",
        username="testuser",
        hashed_password=hash_password("testpassword123"),
        display_name="Test User",
        gdpr_consent=True,
        subscription_tier=SubscriptionTier.FREE,
        is_active=True,
        is_verified=True,
    )
    db_session.add(user)
    await db_session.commit()
    await db_session.refresh(user)
    return user


@pytest_asyncio.fixture
async def auth_headers(client: AsyncClient, test_user):
    response = await client.post("/v1/auth/login", json={
        "email": "test@fitflow.app",
        "password": "testpassword123",
    })
    token = response.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


# ─────────────────────────────────────────────────
# Auth Tests
# ─────────────────────────────────────────────────
class TestAuth:
    @pytest.mark.asyncio
    async def test_register_success(self, client: AsyncClient):
        response = await client.post("/v1/auth/register", json={
            "email": "newuser@fitflow.app",
            "password": "securepassword123",
            "display_name": "New User",
            "gdpr_consent": True,
        })
        assert response.status_code == 201
        data = response.json()
        assert "access_token" in data
        assert "refresh_token" in data
        assert data["user"]["email"] == "newuser@fitflow.app"

    @pytest.mark.asyncio
    async def test_register_without_gdpr_fails(self, client: AsyncClient):
        response = await client.post("/v1/auth/register", json={
            "email": "nogdpr@fitflow.app",
            "password": "password123",
            "display_name": "No GDPR",
            "gdpr_consent": False,
        })
        assert response.status_code == 400
        assert "GDPR" in response.json()["detail"]

    @pytest.mark.asyncio
    async def test_register_duplicate_email(self, client: AsyncClient, test_user):
        response = await client.post("/v1/auth/register", json={
            "email": "test@fitflow.app",
            "password": "password123",
            "display_name": "Duplicate",
            "gdpr_consent": True,
        })
        assert response.status_code == 409

    @pytest.mark.asyncio
    async def test_login_success(self, client: AsyncClient, test_user):
        response = await client.post("/v1/auth/login", json={
            "email": "test@fitflow.app",
            "password": "testpassword123",
        })
        assert response.status_code == 200
        assert "access_token" in response.json()

    @pytest.mark.asyncio
    async def test_login_wrong_password(self, client: AsyncClient, test_user):
        response = await client.post("/v1/auth/login", json={
            "email": "test@fitflow.app",
            "password": "wrongpassword",
        })
        assert response.status_code == 401

    @pytest.mark.asyncio
    async def test_refresh_token(self, client: AsyncClient, test_user):
        login = await client.post("/v1/auth/login", json={
            "email": "test@fitflow.app",
            "password": "testpassword123",
        })
        refresh_token = login.json()["refresh_token"]

        response = await client.post("/v1/auth/refresh", json={
            "refresh_token": refresh_token,
        })
        assert response.status_code == 200
        assert "access_token" in response.json()


# ─────────────────────────────────────────────────
# Workout Tests
# ─────────────────────────────────────────────────
class TestWorkouts:
    @pytest.mark.asyncio
    async def test_create_workout(self, client: AsyncClient, auth_headers):
        from datetime import datetime, timedelta
        started = datetime.utcnow() - timedelta(minutes=35)

        response = await client.post("/v1/workouts", headers=auth_headers, json={
            "activity_type": "running",
            "started_at": started.isoformat(),
            "ended_at": datetime.utcnow().isoformat(),
            "distance_km": 5.2,
            "duration_seconds": 1680,
            "calories": 310,
            "elevation_gain_m": 45.0,
        })
        assert response.status_code == 201
        data = response.json()
        assert data["distance_km"] == 5.2
        assert data["activity_type"] == "running"
        assert data["avg_pace_min_per_km"] is not None

    @pytest.mark.asyncio
    async def test_list_workouts(self, client: AsyncClient, auth_headers):
        response = await client.get("/v1/workouts", headers=auth_headers)
        assert response.status_code == 200
        assert isinstance(response.json(), list)

    @pytest.mark.asyncio
    async def test_workout_deduplication(self, client: AsyncClient, auth_headers):
        from datetime import datetime, timedelta
        started = datetime.utcnow() - timedelta(minutes=20)

        payload = {
            "activity_type": "running",
            "started_at": started.isoformat(),
            "ended_at": datetime.utcnow().isoformat(),
            "distance_km": 3.0,
            "duration_seconds": 900,
            "calories": 180,
            "local_id": "test_dedup_id_12345",
        }

        r1 = await client.post("/v1/workouts", headers=auth_headers, json=payload)
        r2 = await client.post("/v1/workouts", headers=auth_headers, json=payload)
        assert r1.status_code == 201
        assert r2.status_code == 201
        assert r1.json()["id"] == r2.json()["id"]  # Same workout returned

    @pytest.mark.asyncio
    async def test_export_gpx(self, client: AsyncClient, auth_headers):
        from datetime import datetime, timedelta
        started = datetime.utcnow() - timedelta(hours=1)

        create_r = await client.post("/v1/workouts", headers=auth_headers, json={
            "activity_type": "running",
            "started_at": started.isoformat(),
            "ended_at": datetime.utcnow().isoformat(),
            "distance_km": 5.0,
            "duration_seconds": 1500,
            "calories": 280,
            "gps_track": [
                {"lat": 40.7128, "lng": -74.006, "alt": 10, "timestamp": started.isoformat()},
                {"lat": 40.7138, "lng": -74.005, "alt": 11, "timestamp": (started + timedelta(minutes=5)).isoformat()},
            ],
        })
        workout_id = create_r.json()["id"]

        gpx_r = await client.get(f"/v1/workouts/{workout_id}/export/gpx", headers=auth_headers)
        assert gpx_r.status_code == 200
        assert "application/gpx" in gpx_r.headers["content-type"]
        assert "<gpx" in gpx_r.text


# ─────────────────────────────────────────────────
# Analytics Tests
# ─────────────────────────────────────────────────
class TestAnalytics:
    @pytest.mark.asyncio
    async def test_get_summary(self, client: AsyncClient, auth_headers):
        response = await client.get("/v1/analytics/summary", headers=auth_headers)
        assert response.status_code == 200
        data = response.json()
        assert "all_time" in data
        assert "this_week" in data
        assert "streak_days" in data

    @pytest.mark.asyncio
    async def test_get_trends(self, client: AsyncClient, auth_headers):
        response = await client.get("/v1/analytics/trends?period=month", headers=auth_headers)
        assert response.status_code == 200
        data = response.json()
        assert "data" in data
        assert data["period_type"] == "month"

    @pytest.mark.asyncio
    async def test_get_hr_zones(self, client: AsyncClient, auth_headers):
        response = await client.get("/v1/analytics/heart-rate-zones", headers=auth_headers)
        assert response.status_code == 200
        data = response.json()
        assert len(data["zones"]) == 5
        assert "max_hr_estimate" in data


# ─────────────────────────────────────────────────
# Social Tests
# ─────────────────────────────────────────────────
class TestSocial:
    @pytest.mark.asyncio
    async def test_get_feed(self, client: AsyncClient, auth_headers):
        response = await client.get("/v1/social/feed", headers=auth_headers)
        assert response.status_code == 200
        assert isinstance(response.json(), list)

    @pytest.mark.asyncio
    async def test_like_workout(self, client: AsyncClient, auth_headers):
        from datetime import datetime, timedelta
        create_r = await client.post("/v1/workouts", headers=auth_headers, json={
            "activity_type": "running",
            "started_at": (datetime.utcnow() - timedelta(hours=1)).isoformat(),
            "ended_at": datetime.utcnow().isoformat(),
            "distance_km": 5.0,
            "duration_seconds": 1500,
        })
        workout_id = create_r.json()["id"]

        like_r = await client.post(f"/v1/workouts/{workout_id}/like", headers=auth_headers)
        assert like_r.status_code == 200
        assert like_r.json()["liked"] is True
        assert like_r.json()["likes_count"] == 1

        unlike_r = await client.post(f"/v1/workouts/{workout_id}/like", headers=auth_headers)
        assert unlike_r.json()["liked"] is False
        assert unlike_r.json()["likes_count"] == 0


# ─────────────────────────────────────────────────
# Health Check
# ─────────────────────────────────────────────────
class TestHealth:
    @pytest.mark.asyncio
    async def test_health_check(self, client: AsyncClient):
        response = await client.get("/health")
        assert response.status_code == 200
        assert response.json()["status"] == "healthy"
