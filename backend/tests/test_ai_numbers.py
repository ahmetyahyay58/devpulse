"""Uydurma sayı denetimi (docs/ai_katmani.md, "Doğrulama")."""
import pytest

from app.ai.facts import _hour_range
from app.ai.numbers_check import invented_numbers
from app.api.ai import one_paragraph
from tests.test_ai import consent, fake, synced  # noqa: F401  (fixture'lar)

FACTS = {"toplam_commit": 1194, "en_yogun_saat": "10:00-10:59 arası", "gece_payi_yuzde": 2, "oturum_basi_commit": 2.5,
         "yil_degisim_yuzde": -20, "eksik_proje": {"lisans": 4}, "baskin_dil": None, "ortalama_saglik": 55}


@pytest.mark.parametrize("answer", [
    "1194 commit", "1.194 commit", "saat 10.00 civarı", "10:00-10:59 arası", "2,5 commit", "%20 azalmış",
    "4 projede lisans yok", "gece (00:00-06:00) payın %2.", "100 üzerinden 55", "Hiç sayı yok."])
def test_given_numbers_pass(answer):
    assert invented_numbers(answer, FACTS) == []


@pytest.mark.parametrize("answer,bad", [
    ("1200 commit", ["1200"]), ("%98 gündüz", ["98"]), ("saat 11:30", ["11:30"]), ("3 proje, 4 lisans", ["3"]),
    ("2 saatlik boşluk, 7 gün", ["7"])])
def test_invented_numbers_are_found(answer, bad):
    assert invented_numbers(answer, FACTS) == bad


def test_definition_constants_only_count_with_their_own_fact():
    assert invented_numbers("100 üzerinden", {"toplam_commit": 5}) == ["100"]


def test_hour_is_sent_as_a_range():
    assert _hour_range(9) == "09:00-09:59 arası" and _hour_range(None) is None


def test_bullets_become_one_paragraph():
    assert one_paragraph("* Bir.\n* İki.\n\n- Üç.") == "Bir. İki. Üç."


def test_answer_with_invented_number_is_not_shown(api, synced, fake):
    consent(api, synced)
    fake.text = "Tam 987 gün üst üste çalışmışsın."
    body = api.post("/ai/ask", json={"question": "ozet"}, headers=synced).json()
    assert body["source"] == "sablon" and "987" not in body["answer"]
    assert "olmayan bir sayı" in body["reason"] and body["remaining"] == 99
