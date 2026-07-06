"""Runner Up Email Service (AWS SES)"""
import logging, boto3
from botocore.exceptions import ClientError
from typing import Optional
from app.core.config import settings

logger = logging.getLogger(__name__)

class EmailService:
    def __init__(self):
        self._client = None

    @property
    def client(self):
        if self._client is None:
            self._client = boto3.client("ses", region_name=settings.AWS_REGION)
        return self._client

    def send_email(self, to_email: str, subject: str, html_body: str, text_body: Optional[str]=None) -> bool:
        try:
            self.client.send_email(
                Source=f"{settings.SES_FROM_NAME} <{settings.SES_FROM_EMAIL}>",
                Destination={"ToAddresses":[to_email]},
                Message={"Subject":{"Data":subject,"Charset":"UTF-8"},"Body":{"Html":{"Data":html_body,"Charset":"UTF-8"},**({"Text":{"Data":text_body,"Charset":"UTF-8"}} if text_body else {})}}
            )
            logger.info(f"Email sent to {to_email}: {subject}")
            return True
        except ClientError as e:
            logger.warning(f"SES send failed to {to_email}: {e}")
            return False

    def send_welcome(self, to_email: str, display_name: str):
        self.send_email(to_email, f"Welcome to Runner Up, {display_name}! 🎉", f"<html><body style=\'font-family:sans-serif;background:#0A0D14;color:#fff;padding:24px;\'><h1 style=\'color:#00D46A;\'>Welcome to Runner Up, {display_name}!</h1><p style=\'color:#9CA3AF;\'>You\'re all set to start tracking your fitness journey.</p><a href=\'https://runnerup.app\' style=\'background:#00D46A;color:#000;padding:14px 28px;border-radius:10px;text-decoration:none;font-weight:700;display:inline-block;\'>OPEN RUNNER UP</a></body></html>")

    def send_subscription_confirmation(self, to_email: str, display_name: str, tier: str, renewal_date: str):
        label = "Pro Yearly" if tier=="pro_yearly" else "Pro Monthly"
        self.send_email(to_email, "Your Runner Up Pro subscription is active ⭐", f"<html><body style=\'font-family:sans-serif;background:#0A0D14;color:#fff;padding:24px;\'><h1 style=\'color:#00D46A;\'>You\'re Pro, {display_name}!</h1><p style=\'color:#9CA3AF;\'>Plan: <strong style=\'color:#fff;\'>{label}</strong></p><p style=\'color:#9CA3AF;\'>Next renewal: <strong style=\'color:#fff;\'>{renewal_date}</strong></p></body></html>")

    def send_weekly_summary(self, to_email: str, display_name: str, workouts: int, distance_km: float, calories: int, streak: int):
        self.send_email(to_email, f"Your Runner Up week: {workouts} workouts, {distance_km:.1f}km 🏃", f"<html><body style=\'font-family:sans-serif;background:#0A0D14;color:#fff;padding:24px;\'><h1 style=\'color:#00D46A;\'>Your Week, {display_name}!</h1><p style=\'color:#9CA3AF;\'>{workouts} workouts · {distance_km:.1f} km · {calories:,} kcal · 🔥{streak} day streak</p></body></html>")

    def send_gdpr_export(self, to_email: str, display_name: str, download_url: str):
        self.send_email(to_email, "Your Runner Up data export is ready", f"<html><body style=\'font-family:sans-serif;background:#0A0D14;color:#fff;padding:24px;\'><h1>Your Data Export</h1><p style=\'color:#9CA3AF;\'>Hi {display_name}, your data export is ready. This link expires in 24 hours.</p><a href=\'{download_url}\' style=\'background:#4FACFE;color:#000;padding:14px 28px;border-radius:10px;text-decoration:none;font-weight:700;display:inline-block;\'>DOWNLOAD MY DATA</a></body></html>")

email_service = EmailService()
