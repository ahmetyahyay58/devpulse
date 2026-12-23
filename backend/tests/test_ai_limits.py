"""Günlük AI sınırı (docs/ai_katmani.md, "Günlük sınır")."""
from datetime import date

import pytest

from app.ai import limits
from app.api import ai
from app.config import settings
from tests.test_ai import _project_id, consent, fake, synced  # noqa: F401  (fixture'lar)


@pytest.fixture
def small(monkeypatch):
    """Demo kullanıcının sınırı 2; önbellek her soruda kapalıymış gibi farklı sorular sorulur."""
    monkeypatch.setattr(settings, "ai_daily_limit_demo", 2)


def ask(api, headers, q):
    return api.post("/ai/ask", json={"question": q}, headers=headers).json()


def test_status_shows_full_right_and_demo_has_its_own_limit(api, synced, login_as):
    demo = api.get("/ai/status", headers=synced).json()
    assert (demo["remaining"], demo["daily_limit"]) == (100, 100)
    own = api.get("/ai/status", headers=login_as("U_me", "demo-gelistirici")).json()  # login'e değil kimliğe bakılır
    assert (own["remaining"], own["daily_limit"]) == (20, 20)


def test_new_answers_use_the_limit_then_template(api, synced, fake, small):
    consent(api, synced)
    assert ask(api, synced, "ozet")["remaining"] == 1
    assert ask(api, synced, "guclu")["remaining"] == 0
    full = ask(api, synced, "gelistir")
    assert full["source"] == "sablon" and full["reason"] == limits.USER_FULL and full["answer"]
    assert len(fake.requests) == 2  # sınır dolunca Google'a gidilmez


def test_cached_answer_is_free_even_when_limit_is_full(api, synced, fake, small):
    consent(api, synced)
    ask(api, synced, "ozet")
    assert ask(api, synced, "ozet")["remaining"] == 1
    ask(api, synced, "guclu")
    again = ask(api, synced, "ozet")
    assert again["source"] == "llm" and again["remaining"] == 0


def test_right_is_given_back_when_google_does_not_answer(api, synced, fake, small):
    consent(api, synced)
    fake.status = 429
    for _ in range(3):
        assert ask(api, synced, "ozet")["remaining"] == 2


def test_new_day_renews_the_right(api, synced, fake, small, monkeypatch):
    consent(api, synced)
    ask(api, synced, "ozet")
    ask(api, synced, "guclu")
    monkeypatch.setattr(limits, "today", lambda: date(2099, 1, 1))
    assert api.get("/ai/status", headers=synced).json()["remaining"] == 2
    assert ask(api, synced, "gelistir")["remaining"] == 1


def test_total_limit_covers_all_users_with_its_own_reason(api, synced, fake, login_as, monkeypatch):
    monkeypatch.setattr(settings, "ai_daily_limit_total", 1)
    consent(api, synced)
    ask(api, synced, "ozet")
    other = login_as("U_baska", "baska")
    consent(api, other)
    body = ask(api, other, "ozet")
    assert body["source"] == "sablon" and body["reason"] == limits.GLOBAL_FULL and body["remaining"] == 20


def test_interview_uses_the_same_right_and_rejected_answer_counts(api, synced, fake, small):
    consent(api, synced)
    pid = _project_id(api, synced)
    fake.text = "Üç soru değil."  # Google cevap verdi ama biçim uymadı: hak yine kullanıldı
    body = api.post("/ai/interview", json={"project_id": pid}, headers=synced).json()
    assert body["source"] == "sablon" and body["remaining"] == 1
    fake.text = "Neden bu dil?\nEn zor hata neydi?\nNeyi farklı yapardın?"
    assert api.post("/ai/interview", json={"project_id": pid}, headers=synced).json()["remaining"] == 0


def test_without_consent_nothing_is_counted(api, synced, fake, small):
    assert ask(api, synced, "ozet")["remaining"] == 2


def test_reserve_never_exceeds_limit_in_parallel(api, synced, db, monkeypatch):
    from concurrent.futures import ThreadPoolExecutor

    from app.models import User
    monkeypatch.setattr(settings, "ai_daily_limit_demo", 3)
    user = db.query(User).one()
    with ThreadPoolExecutor(8) as pool:
        slots = list(pool.map(lambda _: limits.reserve(user), range(8)))
    assert sum(s.refused is None for s in slots) == 3
