import os
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy.exc import IntegrityError

from .db import Base, SessionLocal, engine
from .routes import admin, auth, student, teacher
from .seed import seed


@asynccontextmanager
async def lifespan(_: FastAPI):
    Base.metadata.create_all(engine)
    with SessionLocal() as db:
        seed(db)
    yield


app = FastAPI(title="School ERP API", lifespan=lifespan)
app.add_middleware(
    CORSMiddleware,
    allow_origins=[o.strip().rstrip("/") for o in os.getenv("CORS_ORIGINS", "").split(",") if o.strip()],
    allow_methods=["*"],
    allow_headers=["Authorization", "Content-Type"],
)


@app.exception_handler(IntegrityError)
def conflict(_: Request, __: IntegrityError):
    return JSONResponse({"detail": "This record conflicts with an existing one"}, status_code=409)


@app.get("/health")
def health():
    return {"status": "ok"}


for module in (auth, admin, teacher, student):
    app.include_router(module.router)
