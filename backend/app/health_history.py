"""Proje sağlığı geçmişi: senkron sonunda kayıt (docs/metrikler.md "Gelişim").

Yalnız puanlanan repolar ve yalnız skor ya da eksik listesi son kayıttan farklıysa yazılır;
değişmeyen senkron satır eklemez.
"""
from datetime import datetime

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.metrics.projects import WEEKS, RepoFacts, project_health
from app.models import Repo, RepoHealthHistory


def repo_facts(r: Repo, commit_count: int = 0, weekly_commits: list[int] | None = None) -> RepoFacts:
    """Veritabanı satırından saf hesap girdisi (GET /projects ve geçmiş kaydı aynı yoldan)."""
    return RepoFacts(
        name=r.name, is_owner=r.is_owner, is_fork=r.is_fork, is_private=r.is_private,
        primary_language=r.primary_language, description=r.description,
        has_readme=r.has_readme, license_spdx=r.license_spdx, topics=list(r.topics or []),
        pushed_at=r.pushed_at, commit_count=commit_count, readme_bytes=r.readme_bytes,
        is_archived=r.is_archived, weekly_commits=weekly_commits or [0] * WEEKS,
    )


def record_health(db: Session, user_id: int, now: datetime) -> int:
    """Kullanıcının puanlanan repoları için değişen sağlık durumunu yazar. Yazılan satır sayısı."""
    last: dict[int, tuple[int, list[str]]] = {
        repo_id: (score, list(missing))
        for repo_id, score, missing in db.execute(
            select(RepoHealthHistory.repo_id, RepoHealthHistory.score, RepoHealthHistory.missing)
            .join(Repo, Repo.id == RepoHealthHistory.repo_id)
            .where(Repo.user_id == user_id)
            .distinct(RepoHealthHistory.repo_id)  # PostgreSQL DISTINCT ON: repo başına en son kayıt
            .order_by(RepoHealthHistory.repo_id, RepoHealthHistory.recorded_at.desc(),
                      RepoHealthHistory.id.desc())
        )
    }
    written = 0
    for repo in db.scalars(select(Repo).where(Repo.user_id == user_id)):
        p = project_health(repo_facts(repo), now)
        if p.score is None:
            continue  # fork ya da başkasının reposu: puanlanmaz
        missing = [c.key for c in p.checks if c.status == "missing"]
        if last.get(repo.id) == (p.score, missing):
            continue
        db.add(RepoHealthHistory(repo_id=repo.id, recorded_at=now, score=p.score, missing=missing))
        written += 1
    return written
