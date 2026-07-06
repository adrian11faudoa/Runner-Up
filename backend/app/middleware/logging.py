"""Structured JSON logging middleware for CloudWatch."""
import json, time, uuid, os, logging
from contextvars import ContextVar
from typing import Callable
from fastapi import Request, Response
from starlette.middleware.base import BaseHTTPMiddleware

request_id_ctx: ContextVar[str] = ContextVar("request_id", default="")
logger = logging.getLogger("runnerup")

class JSONFormatter(logging.Formatter):
    _env = os.environ.get("ENVIRONMENT","development")
    def format(self, record):
        obj = {"timestamp":self.formatTime(record,"%Y-%m-%dT%H:%M:%S.%f"),"level":record.levelname,"logger":record.name,"message":record.getMessage(),"environment":self._env,"request_id":request_id_ctx.get("")}
        if record.exc_info: obj["exception"]=self.formatException(record.exc_info)
        return json.dumps(obj)

def configure_logging():
    env = os.environ.get("ENVIRONMENT","development")
    if env in ("prod","staging"):
        h=logging.StreamHandler(); h.setFormatter(JSONFormatter()); logging.root.handlers=[h]; logging.root.setLevel(logging.INFO)
        for n in ["uvicorn.access","sqlalchemy.engine","botocore"]: logging.getLogger(n).setLevel(logging.WARNING)
    else:
        logging.basicConfig(level=logging.DEBUG, format="%(asctime)s [%(levelname)s] %(name)s: %(message)s")

class LoggingMiddleware(BaseHTTPMiddleware):
    SKIP = {"/health","/metrics","/favicon.ico"}
    async def dispatch(self, request: Request, call_next: Callable) -> Response:
        req_id = request.headers.get("X-Request-Id") or uuid.uuid4().hex[:16]
        request_id_ctx.set(req_id)
        start = time.monotonic()
        if request.url.path not in self.SKIP:
            logger.info(f"{request.method} {request.url.path}", extra={"extra":{"path":request.url.path,"method":request.method,"client_ip":request.headers.get("X-Forwarded-For","unknown"),"request_id":req_id}})
        try:
            response = await call_next(request)
        except Exception as exc:
            logger.error(f"Unhandled exception: {exc}", exc_info=True)
            raise
        dur = int((time.monotonic()-start)*1000)
        if request.url.path not in self.SKIP:
            lvl = logging.WARNING if response.status_code>=400 else logging.INFO
            logger.log(lvl, f"{request.method} {request.url.path} → {response.status_code} ({dur}ms)")
        response.headers["X-Request-Id"]=req_id; response.headers["X-Response-Time"]=f"{dur}ms"
        return response
