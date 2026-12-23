"""Uygulama ayarları. Değerler ortam değişkenlerinden ya da backend/.env dosyasından okunur."""
from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    # SQLAlchemy bağlantı adresi; "+psycopg" sürücüsü psycopg 3'ü kullanır.
    database_url: str = "postgresql+psycopg://devpulse:devpulse@localhost:5432/devpulse"

    @field_validator("database_url")
    @classmethod
    def _psycopg_driver(cls, v: str) -> str:
        """Neon/Render "postgresql://..." verir; SQLAlchemy bunu psycopg2 sanar. Sürücüyü psycopg 3 yap."""
        for prefix in ("postgresql://", "postgres://"):
            if v.startswith(prefix):
                return "postgresql+psycopg://" + v[len(prefix):]
        return v

    # Yalnızca komut satırı senkronu (py -m app.sync) için kişisel token.
    # API bu değeri kullanmaz; API'de token her istekte telefondan gelir.
    github_token: str | None = None

    # GitHub OAuth App (github.com/settings/developers). Secret yalnızca burada durur,
    # mobil uygulamaya asla girmez.
    github_client_id: str | None = None
    github_client_secret: str | None = None
    # Android için ikinci OAuth App (geri dönüş adresi devpulse://oauth-callback).
    github_android_client_id: str | None = None
    github_android_client_secret: str | None = None
    # Yalnızca herkese açık veri: profil okuma yetkisi yeterli.
    github_oauth_scope: str = "read:user"

    # Oturum belirteci (JWT, HS256). Anahtar uzun ve rastgele olmalı; .env'de tutulur.
    jwt_secret: str | None = None
    jwt_ttl_days: int = 7

    # Demo kullanıcının veri dosyası; boşsa backend/demo/demo_user.json (testler küçük dosya verir).
    demo_file: str | None = None

    # AI katmanı (docs/ai_katmani.md): Google Gemini API. Anahtar yoksa her yerde şablon cevap.
    gemini_api_key: str | None = None
    # Lite: ölçümde hızlı ve erişilebilir (16 Kas: flash-latest 503 "yoğun talep" döndü). Ana model
    # yoğun/kotasız/zaman aşımlıysa bir kez yedeğe düşülür (docs/ai_katmani.md).
    gemini_model: str = "gemini-flash-lite-latest"
    gemini_fallback_model: str | None = "gemini-3.1-flash-lite"
    # Günlük sınırlar (AI_DAILY_LIMIT vb. ortam değişkeniyle değişir). Demo hesabı ortak: daha yüksek.
    ai_daily_limit: int = 20
    ai_daily_limit_demo: int = 100
    ai_daily_limit_total: int = 500  # bütün kullanıcıların toplamı; Google kotasını korur


settings = Settings()
