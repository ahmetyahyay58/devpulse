# AI katmanı (Faz 6)

Bu belge, LLM'e neyin gidip neyin gitmediğini ve LLM olmadığında ne olduğunu tanımlar.
Kod `backend/app/ai/` bu belgeye uyar; sözleşme değişirse önce burası güncellenir.

## İlkeler
- **Ana yol şablondur.** Her soru için şablon bir cevap vardır (`app/ai/questions.py`). LLM yalnızca
  isteğe bağlı bir ektir: anahtar yoksa, kullanıcı onay vermediyse, istek zaman aşımına uğrarsa,
  kota dolarsa (429) ya da cevap boş/uzun gelirse şablon gösterilir. Kullanıcı hata görmez; cevabın
  altında kaynağı yazar ("Yapay zekâ" ya da "Şablon").
- **LLM'e yalnızca toplu sayılar gider.** Kullanıcı adı, repo adı, commit mesajı, kod, dosya adı,
  e-posta gitmez. Giden veri `app/ai/facts.py` içinde tek yerde kurulur; uygulamadaki
  "LLM'e giden veri" ekranı aynı fonksiyonun çıktısını gösterir (`GET /ai/facts`).
- **Onay sunucuda tutulur.** `users.ai_consent_at` boşsa sunucu LLM'i hiç çağırmaz. Onay Profil
  ekranından kapatılabilir (`POST /ai/consent`).
- **LLM yorumlar, hesaplamaz.** Sayılar metrik katmanından gelir; LLM'den yalnızca onları kısa,
  yargısız Türkçe cümlelere çevirmesi istenir. Commit sayısı üretkenlik ya da kalite ölçmez
  kuralı istemde de yazar.

## Sağlayıcı
- Google Gemini API, ücretsiz katman (geliştirici kararı, 16 Kas 2026). Anahtar `GEMINI_API_KEY`.
  İstek REST ile atılır (`generateContent`, `httpx`); ek SDK yok.
- Model: ana `gemini-flash-lite-latest`, yedek `gemini-3.1-flash-lite` (`GEMINI_MODEL`,
  `GEMINI_FALLBACK_MODEL`). Seçim ölçüme dayanır (16 Kas): Flash "yoğun talep" diyerek 503 ve
  zaman aşımı verdi, Lite 1,3-3,2 sn'de cevap verdi. Yedek 23 Ara'da değişti: `gemini-flash-latest`
  7 sn, 34 sn ve 60 sn üstü sürdü (12 sn sınırında işe yaramaz), 3.1 Flash-Lite 0,8-1,4 sn (3'er
  deneme). Yedeğe yalnızca yoğunluk (5xx), kota (429), kaldırılmış model (404) ya da zaman aşımında
  (12 sn) bir kez geçilir; geçersiz anahtar gibi hatalarda doğrudan şablon.
- Hata olunca Google'ın kısa hata kodu loga ve şablon sebebinin sonuna yazılır (ör. "400
  API_KEY_INVALID"); Google'ın açıklama metni yalnız sunucu logundadır, anahtar hiçbirinde yazmaz.
- Ücretsiz katman koşulu: Google, ücretsiz kotada gönderilen içeriği ve cevapları ürünlerini
  geliştirmek için kullanabilir, insan inceleyiciler okuyabilir. Bu yüzden zaten yalnız toplu
  sayılar gönderilir; aydınlatma metni bunu açıkça yazar.
- Kota düşüktür (dakikada birkaç istek). Aynı kullanıcı, aynı soru ve aynı sayılar için cevap
  sunucu belleğinde saklanır (önbellek; sunucu yeniden başlayınca boşalır, diske yazılmaz).

## Günlük sınır (23 Ara 2026)
Google'ın ücretsiz kotası ortaktır; tek bir kullanıcı onu bitirmesin diye yeni cevaplar sayılır
(`app/ai/limits.py`).

| Sınır | Varsayılan | Ortam değişkeni |
|---|---|---|
| Kullanıcı başına | günde 20 | `AI_DAILY_LIMIT` |
| Demo hesabı (herkes ortak kullanır) | günde 100 | `AI_DAILY_LIMIT_DEMO` |
| Bütün kullanıcılar toplamı | günde 500 | `AI_DAILY_LIMIT_TOTAL` |

- **Ne sayılır:** Google'dan gelen her yeni cevap (hazır sorular, "Neden?", ipucu ve mülakat koçu
  aynı haktan yer). Önbellekten gelen cevap sayılmaz; hak bitince de gösterilir. Google cevap
  vermezse hak geri verilir. Cevap gelip denetimden geçmezse hak kullanılmış sayılır (kota harcandı).
- **Gün:** Türkiye saatiyle gece yarısı yenilenir (herkes için aynı).
- **Hak bitince:** şablon cümle ve "Bugünkü yapay zekâ hakkın doldu, yarın yenilenir." Son 5 hakta
  uygulama kalan sayıyı yazar. Toplam sınır dolarsa sebep ayrı yazılır.
- **Saklanan:** yalnız `users.ai_day` ve `users.ai_count` (gün ve adet). Hangi sorunun sorulduğu ve
  cevap saklanmaz. Sunucu belleği uyuyunca silindiği için sayaç veritabanındadır.
- Toplam sınır, `users` satırlarındaki o günkü adetlerin toplamıdır; hesabını silenin adedi düşer ve
  aynı anda gelen birkaç istek sınırı az aşabilir. Asıl güvence Google'ın kendi kotasıdır (429).

## Giden sayılar (`facts`)
Hepsi var olan metriklerden okunur (tanımlar `docs/metrikler.md`). Yüzdeler tam sayıya yuvarlanır.
Her grubun güven durumu (`yetersiz` / `dusuk` / `normal`) da gider; istem "yetersiz" konuda yorum
yapmamasını, "dusuk"ta temkinli olmasını söyler.

| Anahtar | Kaynak |
|---|---|
| `toplam_commit`, `aktif_gun`, `repo_sayisi` | Genel Bakış KPI |
| `guncel_seri_gun`, `en_uzun_seri_gun`, `sureklilik_guveni` | Süreklilik |
| `en_yogun_saat`, `gece_payi_yuzde`, `hafta_sonu_payi_yuzde`, `ritim_guveni` | Ritim |
| `oturum_sayisi`, `oturum_basi_commit`, `ortalama_oturum_dk`, `oturum_guveni` | Oturum |
| `commit_turleri_yuzde` (tür adı → yüzde), `tur_guveni` | Commit türleri |
| `olagan_disi_gun` | Anomali (işaretlenen gün sayısı) |
| `puanlanan_proje`, `ortalama_saglik`, `eksik_proje` (eksik adı → repo sayısı) | Proje sağlığı |
| `dil_sayisi`, `baskin_dil`, `baskin_dil_yuzde`, `cesitlilik`, `teknoloji_guveni` | Teknoloji |
| `yil_degisim_yuzde`, `yil_guveni` | Yıl kıyası |

Dil adı (ör. "Python") ve tür adı ("Hata düzeltme") genel kategorilerdir, kişiyi tanımlamaz.

**Soruya göre alt küme (en az veri):** Her hazır soru yalnızca kendi konusunun sayılarını gönderir
(ör. "Ritim neden böyle?" yalnız ritim sayılarını). Özet, güçlü yan ve geliştirilecek yan tümünü
gönderir. Alakasız sayıların gitmemesi hem gizliliği hem doğruluğu artırır: ilk denemede model,
ritim sorusunda yıl değişimini ritimle ilişkilendirmişti.

**İstem:** Sistem talimatı her anahtarın anlamını verir (ör. `toplam_commit` tüm geçmiştir, bir yıl
değil; `baskin_dil_yuzde` bayt payıdır, commit payı değil) ve öneriyi somut bir sayıya bağlar
("daha çok dil öğren" gibi genel tavsiye yok). Bu iki kural, ilk denemede görülen bağlam
hatalarından sonra eklendi (`app/ai/gemini.py`, `SYSTEM`).

**Dil (23 Ara 2026):** Cevaplarda "mesai", "seviyesinde seyrediyor", "güvenin normal seviyede" gibi
iş yeri ve rapor dili görüldü. İstem artık bunları yasaklar, iyi ve kötü örnek verir (örnek sayılar
başka, uydurma bir kişinindir; istemde böyle yazar), övgü ve yargı sözcüklerini ("disiplin")
kullandırmaz ve hafta sonu payını eşit dağılımla (2/7) kıyaslatır. `en_yogun_saat` yalın sayı yerine
aralık olarak gider ("10:00-10:59 arası"). Bunlar talimattır, garanti değildir; kesin denetim yalnız
sayılar içindir (bkz. Doğrulama).

## Sorular
Serbest metin soru yoktur: kullanıcı yalnızca hazır sorulardan birini seçer (istem enjeksiyonu ve
kişisel veri riski olmaz). Soru kimlikleri `app/ai/questions.py` içindedir.
- **Sor balonu (5):** özet, güçlü yan, geliştirilecek yan, projeler, çalışma saatleri.
  İlk üçü Genel Bakış'taki AI yorumu kartında çip olarak da görünür.
- **"Neden?" (5):** süreklilik, ritim, oturum, commit türleri, proje sağlığı. Şablon cevabı o
  metriğin "nasıl hesaplandı" özetidir.
- **İpucu (1):** tek cümlelik öneri; Profil'den kapatılabilir (telefonda tutulan bir tercih).

## Mülakat koçu (Faz 8d, 17 Kas 2026)
CV sekmesinde "Mülakat koçu": kullanıcı CV'sindeki projelerden birini seçer; uygulama o proje
hakkında görüşmede sorulabilecek **3 soru** ve **kanıt önerileri** gösterir. Uç nokta
`POST /ai/interview` (`{"project_id": "proj:<node_id>"}`); yalnız kullanıcının kendi, fork olmayan,
arşivsiz, herkese açık repoları (CV ile aynı küme). Kod `app/ai/interview.py`.

**Giden sayılar (yalnız seçilen proje):** `ana_dil`, `araclar` (Docker gibi genel araç adları),
`commit_sayisi`, `aktif_gun` (o repoda commit atılan farklı gün), `sure_ay` (oluşturma ile son push
arası, ay), `saglik_puani`, `eksik_belgeler` (README, lisans... adları), `commit_turleri_yuzde` ve
`tur_guveni` (o reponun commit'leri, aynı sınıflandırıcı). **Repo adı, açıklaması, README'si,
commit mesajları gitmez**; istem projeye "bu proje" der.

- **Sorular:** Şablon yol kurallıdır: (1) teknoloji seçimi (dil ve araçlar), (2) sürece dair soru
  (o repoda en büyük paylı commit türüne göre: hata düzeltme → en zor hata; yeni özellik → en önemli
  özellik; bakım → yeniden düzenleme; belgelendirme → başkasının başlaması; test → test kurgusu;
  tür verisi yetersizse projenin süresi), (3) projeyi anlatma/yeniden yapma (README ya da açıklama
  eksikse "iki dakikada anlat", değilse "bugün yeniden yapsan"). LLM yolu (onay + anahtar): aynı
  sayılarla ayrı bir sistem talimatı ("teknik mülakatçı"), cevap tam 3 satır olmalı, satır başına en
  çok 220 karakter; uymazsa şablon. İstem, sağlık puanı ve commit türü yüzdelerinin uygulamanın iç
  ölçüsü olduğunu, soruda geçmemesini söyler (ilk denemede bir soru "sağlık puanını artırmak" diyordu).
- **Kanıt önerileri LLM'e gitmez:** sunucuda veriden kurallı üretilir ve yalnız telefona döner
  (repo bağlantısı, eksik README/açıklama/lisans, konuşurken söylenebilecek sayılar, CV'deki etki
  cümlesi). Burada repo adı ve bağlantısı görünebilir; çünkü dışarı çıkmaz.
- Önbellek ve onay kuralları `/ai/ask` ile aynı. Cevabın altında kaynak ("Yapay zekâ" / "Şablon")
  ve giden sayılar gösterilir.

## Doğrulama
- LLM cevabı 600 karakteri aşarsa ya da boşsa atılır, şablon gösterilir.
- **Uydurma sayı denetimi** (`app/ai/numbers_check.py`): cevaptaki rakamla yazılmış her sayı giden
  veride ya da sayının tanımında (gece 00-06, oturum 2 saat, puan 0-100) olmalı; değilse cevap
  gösterilmez, şablon kullanılır. Mülakat sorularına da uygulanır. Sınırı: yazıyla yazılan sayıyı
  ("üç") ve doğru sayının yanlış şeye bağlanmasını yakalamaz.
- Testler gerçek Gemini'ye gitmez (sahte HTTP); onaysız ve anahtarsız durumda dış istek
  atılmadığı test edilir; giden gövdede repo adı ve commit mesajı olmadığı test edilir.
