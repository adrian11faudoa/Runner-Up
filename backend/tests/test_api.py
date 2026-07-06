"""Runner Up API Tests"""
import pytest
from datetime import datetime, timedelta

class TestHealth:
    @pytest.mark.asyncio
    async def test_health(self, client):
        r=await client.get("/health"); assert r.status_code==200; assert r.json()["status"]=="healthy"

class TestAuth:
    @pytest.mark.asyncio
    async def test_register(self, client):
        r=await client.post("/v1/auth/register",json={"email":"new@test.com","password":"pass123456","display_name":"New","gdpr_consent":True})
        assert r.status_code==201; assert "access_token" in r.json()

    @pytest.mark.asyncio
    async def test_register_no_gdpr(self, client):
        r=await client.post("/v1/auth/register",json={"email":"x@t.com","password":"p","display_name":"X","gdpr_consent":False})
        assert r.status_code==400

    @pytest.mark.asyncio
    async def test_register_duplicate(self, client, test_user):
        r=await client.post("/v1/auth/register",json={"email":"test@runnerup.app","password":"p","display_name":"D","gdpr_consent":True})
        assert r.status_code==409

    @pytest.mark.asyncio
    async def test_login(self, client, test_user):
        r=await client.post("/v1/auth/login",json={"email":"test@runnerup.app","password":"testpassword123"})
        assert r.status_code==200; assert "access_token" in r.json()

    @pytest.mark.asyncio
    async def test_login_wrong_pw(self, client, test_user):
        r=await client.post("/v1/auth/login",json={"email":"test@runnerup.app","password":"wrong"}); assert r.status_code==401

    @pytest.mark.asyncio
    async def test_refresh(self, client, test_user):
        login=await client.post("/v1/auth/login",json={"email":"test@runnerup.app","password":"testpassword123"})
        r=await client.post("/v1/auth/refresh",json={"refresh_token":login.json()["refresh_token"]}); assert r.status_code==200

class TestUsers:
    @pytest.mark.asyncio
    async def test_get_me(self, client, auth_headers):
        r=await client.get("/v1/users/me",headers=auth_headers); assert r.status_code==200; assert r.json()["email"]=="test@runnerup.app"

    @pytest.mark.asyncio
    async def test_update_profile(self, client, auth_headers):
        r=await client.put("/v1/users/me",headers=auth_headers,json={"display_name":"Updated"}); assert r.status_code==200

    @pytest.mark.asyncio
    async def test_unauthenticated(self, client):
        r=await client.get("/v1/users/me"); assert r.status_code==401

class TestWorkouts:
    def _payload(self, **kw):
        s=datetime.utcnow()-timedelta(minutes=35)
        d={"activity_type":"running","started_at":s.isoformat(),"ended_at":datetime.utcnow().isoformat(),"distance_km":5.0,"duration_seconds":1500,"calories":280,"elevation_gain_m":45.0}
        d.update(kw); return d

    @pytest.mark.asyncio
    async def test_create(self, client, auth_headers):
        r=await client.post("/v1/workouts",headers=auth_headers,json=self._payload())
        assert r.status_code==201; assert r.json()["distance_km"]==5.0; assert r.json()["avg_pace_min_per_km"] is not None

    @pytest.mark.asyncio
    async def test_list(self, client, auth_headers):
        r=await client.get("/v1/workouts",headers=auth_headers); assert r.status_code==200; assert isinstance(r.json(),list)

    @pytest.mark.asyncio
    async def test_dedup(self, client, auth_headers):
        p=self._payload(local_id="dedup_xyz_123")
        r1=await client.post("/v1/workouts",headers=auth_headers,json=p)
        r2=await client.post("/v1/workouts",headers=auth_headers,json=p)
        assert r1.status_code==201; assert r2.status_code==201; assert r1.json()["id"]==r2.json()["id"]

    @pytest.mark.asyncio
    async def test_like_toggle(self, client, auth_headers):
        c=await client.post("/v1/workouts",headers=auth_headers,json=self._payload()); wid=c.json()["id"]
        l=await client.post(f"/v1/workouts/{wid}/like",headers=auth_headers); assert l.json()["liked"] is True
        u=await client.post(f"/v1/workouts/{wid}/like",headers=auth_headers); assert u.json()["liked"] is False

    @pytest.mark.asyncio
    async def test_gpx_export(self, client, auth_headers):
        p=self._payload(gps_track=[{"lat":40.7128,"lng":-74.006,"alt":10,"timestamp":(datetime.utcnow()-timedelta(minutes=30)).isoformat()},{"lat":40.7138,"lng":-74.005,"alt":11,"timestamp":datetime.utcnow().isoformat()}])
        c=await client.post("/v1/workouts",headers=auth_headers,json=p); wid=c.json()["id"]
        r=await client.get(f"/v1/workouts/{wid}/export/gpx",headers=auth_headers)
        assert r.status_code==200; assert "gpx" in r.headers.get("content-type","")

    @pytest.mark.asyncio
    async def test_records(self, client, auth_headers):
        r=await client.get("/v1/workouts/records/personal",headers=auth_headers); assert r.status_code==200; assert "longest_distance" in r.json()

class TestAnalytics:
    @pytest.mark.asyncio
    async def test_summary(self, client, auth_headers):
        r=await client.get("/v1/analytics/summary",headers=auth_headers); assert r.status_code==200; assert "all_time" in r.json(); assert "streak_days" in r.json()

    @pytest.mark.asyncio
    async def test_trends(self, client, auth_headers):
        r=await client.get("/v1/analytics/trends?period=month",headers=auth_headers); assert r.status_code==200; assert r.json()["period_type"]=="month"

    @pytest.mark.asyncio
    async def test_hr_zones(self, client, auth_headers):
        r=await client.get("/v1/analytics/heart-rate-zones",headers=auth_headers); assert r.status_code==200; assert len(r.json()["zones"])==5

class TestSync:
    @pytest.mark.asyncio
    async def test_status(self, client, auth_headers):
        r=await client.get("/v1/sync/status",headers=auth_headers); assert r.status_code==200; assert "server_time" in r.json()

    @pytest.mark.asyncio
    async def test_pull(self, client, auth_headers):
        r=await client.get("/v1/sync/pull",headers=auth_headers); assert r.status_code==200; assert "workouts" in r.json()

    @pytest.mark.asyncio
    async def test_push(self, client, auth_headers):
        s=datetime.utcnow()-timedelta(minutes=20)
        r=await client.post("/v1/sync/push",headers=auth_headers,json={"device_id":"test-dev","items":[{"entity_type":"workout","entity_id":"sync_test_001","operation":"create","client_updated_at":datetime.utcnow().isoformat(),"payload":{"activity_type":"walking","started_at":s.isoformat(),"ended_at":datetime.utcnow().isoformat(),"distance_km":2.0,"duration_seconds":1200,"calories":120}}]})
        assert r.status_code==200; assert r.json()["processed"]>=0

class TestPayments:
    @pytest.mark.asyncio
    async def test_pricing(self, client):
        r=await client.get("/v1/payments/pricing"); assert r.status_code==200; assert len(r.json()["plans"])>=3

    @pytest.mark.asyncio
    async def test_status(self, client, auth_headers):
        r=await client.get("/v1/payments/status",headers=auth_headers); assert r.status_code==200; assert r.json()["tier"]=="free"

class TestSocial:
    @pytest.mark.asyncio
    async def test_feed(self, client, auth_headers):
        r=await client.get("/v1/social/feed",headers=auth_headers); assert r.status_code==200; assert isinstance(r.json(),list)

    @pytest.mark.asyncio
    async def test_search(self, client, auth_headers):
        r=await client.get("/v1/social/search?q=test",headers=auth_headers); assert r.status_code==200

class TestChallenges:
    @pytest.mark.asyncio
    async def test_list(self, client, auth_headers):
        r=await client.get("/v1/challenges",headers=auth_headers); assert r.status_code==200; assert isinstance(r.json(),list)

    @pytest.mark.asyncio
    async def test_achievements(self, client, auth_headers):
        r=await client.get("/v1/challenges/achievements/all",headers=auth_headers); assert r.status_code==200
