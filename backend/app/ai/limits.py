"""Günlük yapay zekâ sınırı (docs/ai_katmani.md, "Günlük sınır").

Sayaç veritabanındadır (users.ai_day, users.ai_count): sunucu uyuyunca bellek silinir, sayaç silinmez.
Yalnız gün ve adet tutulur; hangi sorunun sorulduğu tutulmaz.
"""
from dataclasses import dataclass
from datetime import date, datetime
from zoneinfo import ZoneInfo

from sqlalchemy import case, func, or_, select, update

from app.config import settings
from app.db import SessionLocal
from app.models import User

# "Bugün" herkes için aynı: toplam sınır tek güne göre sayılır, demo hesabı ortak kullanılır.
DAY_ZONE = ZoneInfo("Europe/Istanbul")
DEMO_NODE_PREFIX = "DEMO_"  # app/sync/demo_generator.py; gerçek GitHub kimlikleri böyle başlamaz

USER_FULL = "Bugünkü yapay zekâ hakkın doldu, yarın yenilenir."
GLOBAL_FULL = "Uygulamanın bugünkü toplam yapay zekâ sınırı doldu, yarın yenilenir."


def today() -> date:
    return datetime.now(DAY_ZONE).date()


def limit_for(user: User) -> int:
    demo = user.github_node_id.startswith(DEMO_NODE_PREFIX)
    return settings.ai_daily_limit_demo if demo else settings.ai_daily_limit


def remaining(user_id: int) -> int:
    """Kullanıcının bugün kalan hakkı (gün değiştiyse tamamı)."""
    with SessionLocal() as db:
        user = db.get(User, user_id)
        used = user.ai_count if user.ai_day == today() else 0
        return max(0, limit_for(user) - used)


@dataclass(frozen=True)
class Slot:
    """Ayrılan bir hak. Ayrılamadıysa `refused` sebebi taşır."""

    user_id: int
    day: date
    refused: str | None = None

    def refund(self) -> None:
        """Google'dan cevap gelmedi: hak geri verilir."""
        with SessionLocal() as db:
            db.execute(update(User).where(User.id == self.user_id, User.ai_day == self.day, User.ai_count > 0)
                       .values(ai_count=User.ai_count - 1))
            db.commit()


def reserve(user: User) -> Slot:
    """İstekten önce bir hak ayırır. Denetim ve artış tek SQL komutunda: aynı anda gelen iki istek
    sınırı aşamaz (toplam sınır yaklaşıktır, birkaç istek aşabilir)."""
    day = today()
    with SessionLocal() as db:
        total = db.scalar(select(func.coalesce(func.sum(User.ai_count), 0)).where(User.ai_day == day))
        if total >= settings.ai_daily_limit_total:
            return Slot(user.id, day, GLOBAL_FULL)
        limit = limit_for(user)
        fresh = User.ai_day.is_distinct_from(day)
        row = db.execute(
            update(User).where(User.id == user.id, limit > 0, or_(fresh, User.ai_count < limit))
            .values(ai_day=day, ai_count=case((fresh, 1), else_=User.ai_count + 1)).returning(User.id)
        ).first()
        db.commit()
    return Slot(user.id, day, None if row else USER_FULL)
