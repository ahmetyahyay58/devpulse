"""Uydurma sayı denetimi (docs/ai_katmani.md, "Doğrulama"): cevaptaki her rakam giden veride olmalı.

Yalnız rakamla yazılan sayılara bakar; yazıyla yazılanı ("üç") ve doğru sayının yanlış yerde
kullanılmasını yakalayamaz.
"""
import re

_NUMBER = re.compile(r"\d+(?:[.,:]\d+)*")

# Sayıların tanımından gelen sabitler (istemde yazar, veride yoktur): anahtar -> sabitler.
_DEFINITIONS = {
    "gece_payi_yuzde": {0, 6},  # gece: 00-06 arası
    "oturum_sayisi": {2},  # oturum: 2 saatten az boşluk
    "ortalama_saglik": {0, 100},  # 0-100 puan
}


def _readings(token: str) -> list[set[float]]:
    """Bir yazımın anlamı: her küme, veride en az biri bulunması gereken okunuşlardır."""
    if ":" in token:  # saat: 10:59 -> 10 ve 59
        return [{float(p)} for p in re.split(r"[.,:]", token)]
    options = set()
    if re.fullmatch(r"\d{1,3}(?:[.,]\d{3})+", token):  # 1.194 -> binlik ayırıcı
        options.add(float(re.sub(r"[.,]", "", token)))
    if re.fullmatch(r"\d+(?:[.,]\d+)?", token):  # 2,0 / 10.00
        options.add(float(token.replace(",", ".")))
    return [options]


def _allowed(data: object) -> set[float]:
    if isinstance(data, bool) or data is None:
        return set()
    if isinstance(data, (int, float)):
        return {abs(float(data))}  # azalış cevapta "%20 azaldı" diye yazılır
    if isinstance(data, str):
        return {n for token in _NUMBER.findall(data) for options in _readings(token) for n in options}
    if isinstance(data, dict):
        return set().union(*(_allowed(v) for v in data.values()), *(_DEFINITIONS.get(k, set()) for k in data))
    return set().union(*(_allowed(v) for v in data))


def invented_numbers(answer: str, data: dict) -> list[str]:
    """Cevapta geçip giden veride olmayan sayılar."""
    answer = re.sub(r"(?m)^\s*\d[.)]\s+", "", answer)  # satır başı numaralandırma sayı değildir
    allowed = _allowed(data)
    return [t for t in _NUMBER.findall(answer) if not all(options & allowed for options in _readings(t))]
