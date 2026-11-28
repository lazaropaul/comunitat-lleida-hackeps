from fastapi import APIRouter

from app.api.routes import feed, health, me, reports, social, users

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(me.router)
api_router.include_router(users.router)
api_router.include_router(reports.router)
api_router.include_router(social.router)
api_router.include_router(feed.router)
