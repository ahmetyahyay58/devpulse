"""Aydınlatma metni ve veri silme testleri."""
import re
import json

import httpx
from sqlalchemy import func, select, text

from app import github_oauth
from app.config import settings
from app.models import SyncJob

TABLES = ["users", "repos", "commits", "sync_jobs", "contribution_days", "pull_requests", "review_years",
          "repo_health_history"]


def _rows_of(db, user_id: int) -> dict[str, int]:
    """Her tabloda bu kullanıcıya ait kaç satır kaldı?"""
    q = {
        "users": "SELECT count(*) FROM users WHERE id = :u",
        "repos": "SELECT count(*) FROM repos WHERE user_id = :u",
        "commits": "SELECT count(*) FROM commits c JOIN repos r ON r.id = c.repo_id WHERE r.user_id = :u",
        "sync_jobs": "SELECT count(*) FROM sync_jobs WHERE user_id = :u",
        "contribution_days": "SELECT count(*) FROM contribution_days WHERE user_id = :u",
        "pull_requests": "SELECT count(*) FROM pull_requests WHERE user_id = :u",
        "review_years": "SELECT count(*) FROM review_years WHERE user_id = :u",
        "repo_health_history": "SELECT count(*) FROM repo_health_history h JOIN repos r ON r.id = h.repo_id "
                               "WHERE r.user_id = :u",
    }
    return {t: db.scalar(text(q[t]), {"u": user_id}) for t in TABLES}


# --- Aydınlatma metni ------------------------------------------------------------------

def test_privacy_text_is_public(api):
    resp = api.get("/privacy")  # oturum belirteci yok
    assert resp.status_code == 200
    assert "Saklanmayan veriler" in resp.text
    assert "Verilerimi sil" in resp.text
    assert "Verilerimi indir" in resp.text


def test_privacy_text_matches_requested_scope(api):
    # Metin "yalnızca read:user" diyor; kod başka bir yetki isterse bu test kırılır.
    assert f'Yalnızca "{settings.github_oauth_scope}"' in api.get("/privacy").text


# --- Veri indirme ---------------------------------------------------------------------------

def test_export_contains_all_rows_of_user_only(api, db, demo_auth, login_as):
    api.post("/sync", json={}, headers=demo_auth)
    login_as("U_other", "baskasi")  # başka bir kullanıcı da var

    resp = api.get("/me/export", headers=demo_auth)
    assert resp.status_code == 200
    assert resp.headers["content-disposition"].startswith('attachment; filename="devpulse-verilerim-')
    body = resp.json()
    # Silme testindeki sayılarla aynı: indirilen = silinecek olan.
    assert {k: len(body[k]) for k in ["repos", "commits", "contribution_days", "sync_jobs"]} == {
        "repos": 2, "commits": 6, "contribution_days": 7, "sync_jobs": 1}
    assert body["user"]["github_login"] == "demo-gelistirici"
    assert "baskasi" not in resp.text  # başkasının verisi yok


def test_export_has_every_stored_column(api, db, demo_auth):
    # "Sakladığımız her şeyi veriyoruz" iddiasının denetimi: veritabanındaki her sütun
    # dosyada olmalı. Tabloya sütun eklenip dışa aktarma unutulursa bu test kırılır.
    api.post("/sync", json={}, headers=demo_auth)
    body = api.get("/me/export", headers=demo_auth).json()
    sections = {"users": [body["user"]], "repos": body["repos"], "commits": body["commits"],
                "contribution_days": body["contribution_days"], "sync_jobs": body["sync_jobs"],
                "pull_requests": body["pull_requests"], "review_years": body["review_years"],
                "repo_health_history": body["repo_health_history"]}
    for table, rows in sections.items():
        db_columns = set(db.scalars(text(
            "SELECT column_name FROM information_schema.columns WHERE table_name = :t"), {"t": table}))
        assert set(rows[0]) == db_columns, table


def test_export_requires_session(api):
    assert api.get("/me/export").status_code == 401


# --- Veri silme ---------------------------------------------------------------------------

def test_delete_removes_everything_of_user_only(api, db, demo_auth, login_as):
    api.post("/sync", json={}, headers=demo_auth)  # demo: kullanıcı 1
    other = login_as("U_other", "baskasi")
    # Numarası 2 olmayabilir: ON CONFLICT'li upsert'ler de sequence değeri harcar.
    other_id = db.scalar(text("SELECT id FROM users WHERE github_login = 'baskasi'"))
    assert _rows_of(db, 1) == {"users": 1, "repos": 2, "commits": 6, "sync_jobs": 1, "contribution_days": 7,
                               "pull_requests": 4, "review_years": 2,
                               "repo_health_history": 2}  # iki puanlanan repo, ilk kayıt

    resp = api.request("DELETE", "/me", headers=demo_auth)
    assert resp.status_code == 200
    assert resp.json() == {
        "deleted": {"repos": 2, "commits": 6, "contribution_days": 7, "sync_jobs": 1,
                    "pull_requests": 4, "review_years": 2},
        "github_grant_revoked": None,  # istenmedi
    }
    assert _rows_of(db, 1) == dict.fromkeys(TABLES, 0)  # hiçbir kalıntı yok
    assert _rows_of(db, other_id)["users"] == 1  # başkasına dokunulmadı
    assert api.get("/projects", headers=other).status_code == 200


def test_old_session_token_stops_working(api, demo_auth):
    api.request("DELETE", "/me", headers=demo_auth)
    resp = api.get("/metrics/overview", headers=demo_auth)
    assert resp.status_code == 401
    assert "bulunamadı" in resp.json()["detail"]


def test_delete_requires_session(api):
    assert api.request("DELETE", "/me").status_code == 401


def test_cannot_delete_while_sync_running(api, db, demo_auth):
    api.post("/sync", json={}, headers=demo_auth)
    db.add(SyncJob(user_id=1, status="running"))
    db.commit()

    assert api.request("DELETE", "/me", headers=demo_auth).status_code == 409
    assert _rows_of(db, 1)["repos"] == 2  # hiçbir şey silinmedi


def test_delete_with_github_token_revokes_grant(api, demo_auth, monkeypatch):
    seen = []
    monkeypatch.setattr(github_oauth, "revoke_grant", lambda token: seen.append(token) or True)

    resp = api.request("DELETE", "/me", headers=demo_auth, json={"github_token": "gho_x"})
    assert resp.json()["github_grant_revoked"] is True
    assert seen == ["gho_x"]


# --- GitHub iznini kaldırma (sahte GitHub) ------------------------------------------------

def test_revoke_grant_calls_github_correctly():
    seen = {}

    def github(request: httpx.Request) -> httpx.Response:
        seen.update(method=request.method, url=str(request.url),
                    auth=request.headers["Authorization"], body=json.loads(request.content))
        return httpx.Response(204)

    assert github_oauth.revoke_grant("gho_x", httpx.MockTransport(github)) is True
    assert seen["method"] == "DELETE"
    assert seen["url"] == "https://api.github.com/applications/test-client-id/grant"
    assert seen["auth"].startswith("Basic ")  # client_id:client_secret
    assert seen["body"] == {"access_token": "gho_x"}


def test_revoke_grant_failure_returns_false():
    assert github_oauth.revoke_grant("x", httpx.MockTransport(lambda r: httpx.Response(404))) is False

    def boom(request):
        raise httpx.ConnectError("ağ yok")

    assert github_oauth.revoke_grant("x", httpx.MockTransport(boom)) is False


def test_failed_revoke_does_not_block_deletion(api, db, demo_auth, monkeypatch):
    monkeypatch.setattr(github_oauth, "revoke_grant", lambda token: False)
    resp = api.request("DELETE", "/me", headers=demo_auth, json={"github_token": "gho_x"})
    assert resp.status_code == 200
    assert resp.json()["github_grant_revoked"] is False
    assert db.scalar(select(func.count()).select_from(text("users"))) == 0


def test_export_covers_every_user_table(db):
    # Kullanıcıya bağlı yeni bir tablo eklenip dışa aktarmaya konmazsa bu test kırılır.
    from app.api.account import export_me
    import inspect
    source = inspect.getsource(export_me)
    user_tables = set(db.scalars(text(
        "SELECT DISTINCT tc.table_name FROM information_schema.table_constraints tc "
        "JOIN information_schema.constraint_column_usage ccu ON tc.constraint_name = ccu.constraint_name "
        "WHERE tc.constraint_type = 'FOREIGN KEY' AND ccu.table_name = 'users'")))
    model_names = {"repos": "Repo", "contribution_days": "ContributionDay", "sync_jobs": "SyncJob",
                   "pull_requests": "PullRequest", "review_years": "ReviewYear"}
    assert user_tables == set(model_names)
    for table, model in model_names.items():
        assert re.search(rf'"{table}": _rows\(\s*db, {model},', source), table
