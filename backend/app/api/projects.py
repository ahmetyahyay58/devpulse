"""Projeler uç noktası (oturum belirteci gerekir).

GET /projects  her repo için sağlık skoru, eksikler, durum, son 12 hafta commit ve öneri; genel özet
Hesap mantığı app/metrics/projects.py içinde (saf fonksiyon).
"""
from collections import defaultdict
from datetime import date, datetime, time, timedelta, timezone
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends
from sqlalchemy import func, select

from app.auth import current_user
from app.db import SessionLocal
from app.health_history import repo_facts
from app.metrics.projects import WEEKS, HealthRecord, ProjectsOut, build_projects, health_trend
from app.models import Commit, Repo, RepoHealthHistory, User
from app.metrics.clusters import ClustersOut, build_clusters

router = APIRouter(prefix="/projects", tags=["projeler"])


def weekly_counts(times: list[datetime], tz: ZoneInfo, today: date) -> list[int]:
    """Commit zamanlarını yerel, Pazartesi başlayan son 12 haftaya sayar (eskiden yeniye)."""
    first_monday = today - timedelta(days=today.weekday()) - timedelta(weeks=WEEKS - 1)
    counts = [0] * WEEKS
    for t in times:
        week = (t.astimezone(tz).date() - first_monday).days // 7
        if 0 <= week < WEEKS:
            counts[week] += 1
    return counts


@router.get("", response_model=ProjectsOut)
def projects(user: User = Depends(current_user)) -> ProjectsOut:
    return load_projects(user)


@router.get("/clusters", response_model=ClustersOut)
def clusters(user: User = Depends(current_user)) -> ClustersOut:
    """Repo kümeleri (gözetimsiz k-means; docs/metrikler.md "Repo kümeleri")."""
    return build_clusters(load_projects(user).projects)


def load_projects(user: User) -> ProjectsOut:
    """Başarımlar da kullanır (Vitrin, Belgelendirici, Lisanslı, Katkıcı rozetleri)."""
    tz = ZoneInfo(user.timezone or "UTC")
    now = datetime.now(timezone.utc)
    today = now.astimezone(tz).date()
    # 12 haftalık pencerenin başı (yerel Pazartesi 00:00); bir gün pay bırakılır, kesin sınır
    # weekly_counts'ta yerel güne göre çizilir.
    since = datetime.combine(today - timedelta(weeks=WEEKS, days=1), time(), tz)
    with SessionLocal() as db:
        # LEFT JOIN: commit'i olmayan repolar da listede kalır (sayı 0).
        rows = db.execute(
            select(Repo, func.count(Commit.id))
            .outerjoin(Commit, Commit.repo_id == Repo.id)
            .where(Repo.user_id == user.id)
            .group_by(Repo.id)
        ).all()
        recent: dict[int, list[datetime]] = defaultdict(list)
        for repo_id, authored_at in db.execute(
            select(Commit.repo_id, Commit.authored_at)
            .join(Repo, Repo.id == Commit.repo_id)
            .where(Repo.user_id == user.id, Commit.authored_at >= since)
        ):
            recent[repo_id].append(authored_at)
        facts = [repo_facts(r, count, weekly_counts(recent[r.id], tz, today)) for r, count in rows]
        history: dict[int, list[HealthRecord]] = defaultdict(list)
        for h in db.scalars(
            select(RepoHealthHistory)
            .join(Repo, Repo.id == RepoHealthHistory.repo_id)
            .where(Repo.user_id == user.id)
        ):
            history[h.repo_id].append(HealthRecord(h.recorded_at, h.score, list(h.missing)))
        # Puanlananlar kendi repolarıdır; adları kullanıcı içinde tekildir.
        owned_ids = {r.name: r.id for r, _ in rows if r.is_owner}
    out = build_projects(facts, now)
    for p in out.projects:
        if p.score is not None and p.name in owned_ids:
            p.trend = health_trend(history[owned_ids[p.name]], tz)
    return out
