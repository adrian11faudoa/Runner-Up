import pytest, pytest_asyncio
from httpx import AsyncClient, ASGITransport
from sqlalchemy.ext.asyncio import create_async_engine, async_sessionmaker, AsyncSession
from sqlalchemy.pool import NullPool
from app.main import app
from app.core.database import get_db, Base
from app.core.security import hash_password
from app.models.models import User, SubscriptionTier

TEST_DB = "postgresql+asyncpg://runnerup:runnerup_dev@localhost:5432/runnerup_test"
engine_test = create_async_engine(TEST_DB, poolclass=NullPool)
AsyncTestSession = async_sessionmaker(bind=engine_test, class_=AsyncSession, expire_on_commit=False)

async def override_get_db():
    async with AsyncTestSession() as s:
        yield s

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
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as ac:
        yield ac

@pytest_asyncio.fixture
async def db_session():
    async with AsyncTestSession() as s:
        yield s

@pytest_asyncio.fixture
async def test_user(db_session):
    user=User(email="test@runnerup.app",username="testuser",hashed_password=hash_password("testpassword123"),display_name="Test User",gdpr_consent=True,subscription_tier=SubscriptionTier.FREE,is_active=True,is_verified=True)
    db_session.add(user); await db_session.commit(); await db_session.refresh(user); return user

@pytest_asyncio.fixture
async def auth_headers(client, test_user):
    r=await client.post("/v1/auth/login",json={"email":"test@runnerup.app","password":"testpassword123"})
    return {"Authorization":f"Bearer {r.json()['access_token']}"}
