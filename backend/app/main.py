import asyncio
import logging
from contextlib import asynccontextmanager
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from .api.endpoints import router
from .core.config import settings
from .services.job_manager import job_manager

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger("universal_downloader")

async def cleanup_loop():
    while True:
        try:
            await asyncio.sleep(600)  # run every 10 minutes
            await job_manager.periodic_cleanup()
        except asyncio.CancelledError:
            break
        except Exception as e:
            logger.error(f"Error in cleanup task: {e}")

@asynccontextmanager
async def lifespan(app: FastAPI):
    cleanup_task = asyncio.create_task(cleanup_loop())
    logger.info("Universal Downloader Backend initialized.")
    yield
    cleanup_task.cancel()
    await job_manager.shutdown()
    logger.info("Universal Downloader Backend shutting down.")

app = FastAPI(
    title=settings.app_name,
    version=settings.version,
    description="High-performance media extraction and download backend for Universal Downloader",
    lifespan=lifespan,
)

# CORS (never combine allow_credentials=True with wildcard '*')
allow_wildcard = "*" in settings.cors_allow_origins
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_allow_origins,
    allow_credentials=not allow_wildcard,
    allow_methods=["GET", "POST"],
    allow_headers=["Content-Type", "X-API-Key"],
)

# Safe Global Exception Handler (Never leak stack traces or internal paths)
@app.exception_handler(Exception)
async def global_exception_handler(request: Request, exc: Exception):
    logger.error(f"Unhandled exception on {request.method} {request.url.path}: {exc}", exc_info=True)
    return JSONResponse(
        status_code=500,
        content={"detail": "An internal server error occurred while processing your request."},
    )

app.include_router(router)

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host=settings.host, port=settings.port)
