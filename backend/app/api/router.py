from fastapi import APIRouter

from app.api.routes import (
    feed,
    geo,
    health,
    me,
    official_updates,
    perspectives,
    points,
    pois,
    posts,
    rankings,
    reports,
    rewards,
    social,
    stats,
    transcriptions,
    users,
)

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(me.router)
api_router.include_router(users.router)
# geo before reports: /reports/map and /reports/nearby must match before /reports/{report_id}.
api_router.include_router(geo.router)
api_router.include_router(reports.router)
api_router.include_router(official_updates.router)
api_router.include_router(perspectives.router)
api_router.include_router(social.router)
api_router.include_router(posts.router)
api_router.include_router(feed.router)
api_router.include_router(stats.router)
api_router.include_router(points.router)
api_router.include_router(rankings.router)
api_router.include_router(rewards.router)
api_router.include_router(pois.router)
api_router.include_router(transcriptions.router)
