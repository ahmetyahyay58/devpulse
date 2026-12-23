# DevPulse Aydınlatma Metni

Son güncelleme: 23 Aralık 2026 · Taslak

Bu metin, Harran Üniversitesi Bilgisayar Mühendisliği bitirme projesi olarak geliştirilen DevPulse uygulamasının hangi verileri neden işlediğini açıklar. Bir öğrenci projesi için hazırlanmış taslaktır; hukuki danışmanlık niteliği taşımaz.

## Veri sorumlusu
Uygulamayı geliştiren öğrenci (Ahmet Yahya Yılmaz). İletişim: [iletişim adresi eklenecek]

## Uygulama ne yapar
GitHub hesabındaki herkese açık etkinlikten çalışma alışkanlıklarını (süreklilik, ritim, oturumlar) ve repolarının eksiklerini (README, açıklama, lisans, topic) gösterir. Sonuçlar betimleyicidir; üretkenliği ya da kod kalitesini ölçmez.

## GitHub'dan istenen yetki
Yalnızca "read:user" (profilini okuma). Uygulama özel repolarına ve koduna erişemez, GitHub hesabında hiçbir şeyi değiştiremez.

## Saklanan veriler
- Hesap: GitHub kullanıcı kimliğin (sayısal olmayan iç kimlik), kullanıcı adın, profil fotoğrafının GitHub'daki adresi (fotoğrafın kendisi saklanmaz; uygulama onu doğrudan GitHub'dan yükler), saat dilimin, ilk kayıt, son senkron ve son etkinlik (giriş ya da senkron) zamanı, yapay zekâ yorumlarına onay verdiysen onay zamanı, günlük yapay zekâ sınırı için en son hangi gün kaç yapay zekâ cevabı aldığın (yalnızca gün ve adet; hangi soruyu sorduğun ve cevap veritabanında saklanmaz).
- Repolar: ad, açıklama, ana dil, topic'ler, lisans türü, README olup olmadığı ve bayt boyutu (README'nin içeriği okunmaz), arşivlenip arşivlenmediği, dil dağılımı (dil başına bayt), kök dizindeki dosya adlarından tespit edilen araç adları (ör. Docker; dosya adları ve içerikleri saklanmaz), oluşturma ve son push zamanı, fork ya da özel olup olmadığı. Başkasına ait repolarda sahibin kullanıcı adı saklanmaz.
- Commit'lerin: kimliği (SHA), yazılma zamanı, mesajı, eklenen ve silinen satır sayısı, değişen dosya sayısı, birden fazla yazarı olup olmadığı.
- Katkı takvimi: gün başına toplam katkı sayısı.
- Pull request'lerin: açtığın her PR'ın açılış, merge ve kapanış zamanı, durumu (açık / merge edildi / kapatıldı) ve kendi repona mı açıldığı. PR başlığı, repo adı ve karşı tarafın kullanıcı adı saklanmaz.
- Kod incelemeleri: yıl başına GitHub'ın saydığı inceleme sayısı (yalnız sayı).
- Proje sağlığı geçmişi: kendi repoların için senkron zamanı, sağlık skoru ve eksik kontrollerin adları (ör. "license"); yalnız bir önceki kayıttan farklıysa yazılır. Proje detayındaki "Gelişim" bölümü bundan hesaplanır.
- Senkron kayıtları: ne zaman yapıldığı, kaç istek sürdüğü, varsa hata mesajı.

## Saklanmayan veriler
- E-posta adresin, gerçek adın, commit yazarlarının ad ve e-postaları.
- Başka kişilerin kullanıcı adları (yalnızca sayılar tutulur).
- Kodunun içeriği.
- GitHub erişim anahtarın (token): yalnızca telefonunun güvenli deposunda durur; sunucu onu yalnızca senkron sırasında kullanır ve hiçbir yere yazmaz.

## Yalnızca telefonunda duran veriler
- CV bilgilerin ("Bilgilerim"): adın, e-postan, telefonun, şehrin, LinkedIn adresin, eğitim, deneyim ve sertifika kayıtların, dil düzeylerin, "Hakkımda" metnin ve ilgi alanların yalnızca bu cihazda saklanır (web sürümünde tarayıcının yerel deposunda) ve sunucuya hiç gönderilmez; bu yüzden "Verilerimi indir" dosyasında da yer almaz. Çıkış yaptığında ya da "Verilerimi sil" dediğinde cihazdan da silinir. Yapay zekâya da gönderilmez.
- Haftalık bildirim tercihin (Android, varsayılan kapalı): telefonunda tutulur. Bildirim telefonda planlanır, sunucudan gönderilmez ve içinde sayı yoktur; çıkış yaptığında iptal edilir.
- Paylaşım kartı telefonunda üretilir; yalnızca sen "Paylaş" dersen telefondan çıkar.
- Tema tercihin (Sistem, Açık ya da Koyu): telefonunda tutulur, sunucuya gönderilmez.
- İlk açılış tanıtımını gördüğün bilgisi (yalnızca "görüldü"): tanıtım bir daha gösterilmesin diye telefonunda tutulur, sunucuya gönderilmez.
- Genel Bakış ve Projeler ekranlarının son kopyası (sunucudan gelen hesaplanmış sayılar, repo adların ve eksik listeleri; token yok): ücretsiz sunucu uyurken uygulama açılışta beklemeden son veriyi gösterebilsin diye telefonunda (web'de tarayıcının yerel deposunda) tutulur ve her yenilemede üzerine yazılır. Sunucuda zaten bulunan verinin kopyasıdır, başka yere gönderilmez. Çıkış yaptığında ya da "Verilerimi sil" dediğinde cihazdan da silinir.
- Gördüğün rozetlerin listesi (yalnızca rozet adları, ör. "streak7"): yeni açılan bir rozeti bir kez kutlamak için telefonunda tutulur, sunucuya gönderilmez.

## Verinin işlenme amacı
Sana kendi alışkanlıklarını ve repolarının eksiklerini göstermek. Veriler satılmaz, reklam için kullanılmaz, başka kişilerle paylaşılmaz.

## Veri nereye gider
- GitHub: verinin kaynağıdır; uygulama GitHub API'sinden okur.
- Yapay zekâ hizmeti (Google Gemini API): yalnızca onay verirsen ve yalnızca bir yapay zekâ yorumu istediğinde kullanılır. Gönderilen tek şey hesaplanmış toplu sayılardır (ör. toplam commit, aktif gün, en uzun seri, gece çalışma oranı, proje sağlık ortalaması, en çok kullandığın dilin adı ve payı). Mülakat koçunda yalnızca seçtiğin projenin sayıları, ana dili ve kullandığı araçların genel adları (ör. Docker) gider; projenin adı ve açıklaması gitmez. Kullanıcı adın, repo adların, commit mesajların, kodun ve e-postan gönderilmez; gönderilen sayıları uygulamadaki "Yapay zekâya giden veri" ekranında görebilirsin. Uygulama Gemini'nin ücretsiz katmanını kullanır: Google, bu katmanda gönderilen içeriği ve cevapları kendi ürünlerini geliştirmek için kullanabilir ve insan inceleyiciler okuyabilir. Onayını Profil ekranından istediğin zaman geri alabilirsin; geri aldığında hiçbir şey gönderilmez ve yorumlar hazır şablon cümlelerle gösterilir.
- Sunucu ve veritabanı: Uygulamanın sunucusu Render'da, veritabanı Neon'da çalışır; ikisinin de sunucuları Almanya'dadır (Frankfurt). Bu hizmetleri yalnızca geliştirici yönetir; verilerin bu sağlayıcıların altyapısında, Türkiye dışında saklandığını bilmelisin.

## Verilerini indirme
Uygulamadaki "Verilerimi indir" seçeneği, sunucuda senin hakkında saklanan verilerin tamamını (yukarıdaki "Saklanan veriler" bölümünde sayılanlar) tek bir JSON dosyası olarak verir. Dosya yalnızca sana, oturumunla gönderilir; sunucuda ayrıca bir kopyası oluşturulmaz.

## Saklama süresi ve silme
Veriler en fazla, son etkinliğinden (giriş ya da senkron) sonraki 90 gün saklanır: 90 gün boyunca giriş yapmaz ve senkron başlatmazsan hesabın ve bütün verilerin otomatik olarak, kalıcı biçimde silinir. Sunucu bunu günde bir kez denetler; silinme tarihi uygulamadaki "Verilerim" kartında yazar. Daha önce kendin de silebilirsin: uygulamadaki "Verilerimi sil" seçeneği hesabını ve yukarıda sayılan bütün verileri sunucudan anında ve kalıcı olarak siler; ayrı bir yedek tutulmaz. İstersen aynı anda GitHub'daki DevPulse iznin de kaldırılır. Silmeden sonra yeniden giriş yaparsan veriler GitHub'dan yeniden çekilir.

## Hakların
6698 sayılı Kişisel Verilerin Korunması Kanunu'nun 11. maddesi kapsamında, verilerinin işlenip işlenmediğini öğrenme, düzeltilmesini ya da silinmesini isteme gibi hakların vardır. Verilerini görme ve silme işlemlerini uygulamadan kendin yapabilirsin; diğer talepler için yukarıdaki iletişim adresine yazabilirsin.
