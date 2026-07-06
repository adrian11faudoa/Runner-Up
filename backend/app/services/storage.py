"""Runner Up S3 Storage Service"""
import uuid, boto3, logging
from botocore.config import Config
from botocore.exceptions import ClientError
from typing import Optional
from fastapi import APIRouter, Depends
from pydantic import BaseModel
from app.core.config import settings
from app.core.security import get_current_user
from app.models.models import User

logger = logging.getLogger(__name__)
storage_router = APIRouter()

class S3StorageService:
    def __init__(self):
        self._client = None
        self._bucket = settings.AWS_S3_BUCKET
        self._exports_bucket = settings.AWS_S3_EXPORTS_BUCKET
        self._cdn = settings.CDN_BASE_URL.rstrip("/")
        self._region = settings.AWS_REGION

    @property
    def client(self):
        if self._client is None:
            kwargs = {"region_name": self._region, "config": Config(signature_version="s3v4", retries={"max_attempts":3,"mode":"adaptive"})}
            if settings.USE_MINIO and settings.MINIO_ENDPOINT:
                kwargs["endpoint_url"] = settings.MINIO_ENDPOINT
                kwargs["aws_access_key_id"] = "minioadmin"
                kwargs["aws_secret_access_key"] = "minioadmin123"
            self._client = boto3.client("s3", **kwargs)
        return self._client

    async def generate_upload_url(self, user_id: str, file_type: str, content_type: str, file_extension: str="jpg", expires_in: int=300) -> dict:
        key = f"{file_type}s/{user_id}/{uuid.uuid4().hex[:12]}.{file_extension}"
        try:
            url = self.client.generate_presigned_url("put_object", Params={"Bucket":self._bucket,"Key":key,"ContentType":content_type}, ExpiresIn=expires_in)
            return {"upload_url":url,"key":key,"cdn_url":f"{self._cdn}/{key}","expires_in":expires_in}
        except ClientError as e:
            logger.error(f"Upload URL error: {e}")
            raise

    def upload_bytes(self, data: bytes, key: str, content_type: str, bucket: Optional[str]=None, metadata: Optional[dict]=None) -> str:
        bucket = bucket or self._bucket
        try:
            self.client.put_object(Bucket=bucket, Key=key, Body=data, ContentType=content_type, Metadata=metadata or {}, ServerSideEncryption="AES256")
            return key
        except ClientError as e:
            logger.error(f"S3 upload error: {e}"); raise

    async def upload_gpx_export(self, gpx_data: str, user_id: str, workout_id: str, expires_in: int=3600) -> dict:
        key = f"exports/{user_id}/{workout_id}.gpx"
        self.upload_bytes(gpx_data.encode("utf-8"), key, "application/gpx+xml", bucket=self._exports_bucket, metadata={"user_id":user_id,"workout_id":workout_id})
        url = self.client.generate_presigned_url("get_object", Params={"Bucket":self._exports_bucket,"Key":key}, ExpiresIn=expires_in)
        return {"download_url":url,"expires_in":expires_in,"filename":f"runnerup_{workout_id}.gpx"}

    async def upload_csv_export(self, csv_data: str, user_id: str, workout_id: str, expires_in: int=3600) -> dict:
        key = f"exports/{user_id}/{workout_id}.csv"
        self.upload_bytes(csv_data.encode("utf-8"), key, "text/csv", bucket=self._exports_bucket)
        url = self.client.generate_presigned_url("get_object", Params={"Bucket":self._exports_bucket,"Key":key}, ExpiresIn=expires_in)
        return {"download_url":url,"expires_in":expires_in,"filename":f"runnerup_{workout_id}.csv"}

    async def upload_gdpr_export(self, json_data: str, user_id: str, expires_in: int=86400) -> dict:
        key = f"gdpr-exports/{user_id}/data-export.json"
        self.upload_bytes(json_data.encode("utf-8"), key, "application/json", bucket=self._exports_bucket)
        url = self.client.generate_presigned_url("get_object", Params={"Bucket":self._exports_bucket,"Key":key}, ExpiresIn=expires_in)
        return {"download_url":url,"expires_in":expires_in}

    def delete_user_data(self, user_id: str) -> int:
        deleted = 0
        try:
            paginator = self.client.get_paginator("list_objects_v2")
            for prefix in [f"avatars/{user_id}/",f"workouts/{user_id}/",f"exports/{user_id}/",f"gdpr-exports/{user_id}/"]:
                for page in paginator.paginate(Bucket=self._bucket, Prefix=prefix):
                    objs = page.get("Contents",[])
                    if objs:
                        self.client.delete_objects(Bucket=self._bucket, Delete={"Objects":[{"Key":o["Key"]} for o in objs]})
                        deleted += len(objs)
        except Exception as e:
            logger.warning(f"S3 delete error: {e}")
        return deleted

    def get_public_url(self, key: str) -> str:
        return f"{self._cdn}/{key}"

storage = S3StorageService()

class UploadUrlRequest(BaseModel):
    file_type: str; content_type: str; file_extension: str="jpg"

@storage_router.post("/upload-url")
async def get_upload_url(payload: UploadUrlRequest, current_user: User=Depends(get_current_user)):
    from fastapi import HTTPException
    if payload.file_type not in {"avatar","workout_image"}: raise HTTPException(400,"Invalid file_type")
    if payload.content_type not in {"image/jpeg","image/png","image/webp"}: raise HTTPException(400,"Invalid content_type")
    return await storage.generate_upload_url(user_id=str(current_user.id), file_type=payload.file_type, content_type=payload.content_type, file_extension=payload.file_extension)
