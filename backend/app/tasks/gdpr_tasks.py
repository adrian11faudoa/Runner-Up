"""GDPR deletion tasks"""
import asyncio, logging
from app.tasks.celery_app import celery_app
logger = logging.getLogger(__name__)

@celery_app.task(bind=True, max_retries=3)
def schedule_account_deletion(self, user_id: str):
    try:
        loop = asyncio.new_event_loop(); asyncio.set_event_loop(loop)
        loop.run_until_complete(_delete(user_id))
    except Exception as exc:
        raise self.retry(exc=exc, countdown=3600)

async def _delete(user_id):
    from app.core.database import AsyncSessionLocal
    from app.models.models import User
    from app.services.storage import storage
    from sqlalchemy import select
    deleted = storage.delete_user_data(user_id)
    logger.info(f"Deleted {deleted} S3 files for {user_id}")
    async with AsyncSessionLocal() as db:
        u=(await db.execute(select(User).where(User.id==user_id))).scalar_one_or_none()
        if u: await db.delete(u); await db.commit()
        logger.info(f"Hard deleted user {user_id}")
