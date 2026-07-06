from celery import Celery
from celery.schedules import crontab
from app.core.config import settings

celery_app = Celery("runnerup", broker=settings.REDIS_URL, backend=settings.REDIS_URL)
celery_app.conf.update(task_serializer="json", accept_content=["json"], result_serializer="json", timezone="UTC", enable_utc=True, task_acks_late=True, worker_prefetch_multiplier=1,
    beat_schedule={
        "update-challenges": {"task":"app.tasks.workout_tasks.update_all_challenge_progress","schedule":crontab(hour=2,minute=0)},
    }
)
celery_app.autodiscover_tasks(["app.tasks"])
