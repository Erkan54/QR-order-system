# QR Sipariş Sistemi · Sunucu Prototipi

Kafe/restoran menüsü, masa bilgileri, müşteri hesabı, kampanyalar ve sipariş uçları için Node.js/Express + MySQL sunucu prototipi.

Repo adı serinin ilk deposudur; mevcut `package.json` sürümü `3.0.0` olarak kayıtlıdır. Bu nedenle bu arşive otomatik olarak v1 özellik seti atfedilmez.

## Depodaki içerik

- [`server.js`](server.js): Menü, masalar, kayıt/giriş, kampanya ve sipariş REST uçları.
- [`package.json`](package.json) / `package-lock.json`: Express, mysql2, bcrypt, oturum, QR ve PDF bağımlılıkları.
- `s.sql`, `qr_siparis_clean.sql`: Mevcut eski SQL dosyaları; adında `clean` olması veri içermediğini garanti etmez.

Depoda `public/` istemci klasörü yoktur. Bu checkout tam müşteri/yönetici web arayüzünü içermez; sunucu kodunun beklediği ekranlar ayrıca sağlanmalıdır.

## Yerel geliştirme

```sh
git clone https://github.com/Erkan54/QR-order-system.git
cd QR-order-system
npm ci
```

Ayrı bir test MySQL veritabanı hazırlayıp `.env` içine `DB_HOST`, `DB_USER`, `DB_PASS`, `DB_NAME` değerlerini yazın. `npm start` sunucuyu, `npm run dev` nodemon ile geliştirme akışını başlatır. MySQL bağlantısı olmadan veri uçları kullanılabilir sayılmaz.

Mevcut oturum ve yetki tasarımı bir prototiptir; kaynakta bulunan sabit geliştirme ayarları üretimde kullanılmamalıdır. SQL dökümlerini canlı veritabanına doğrudan yüklemeyin; yalnızca gerekli şema ve test verisini hazırlayın.

Tam arayüz ve güncel kurulum dokümanı için [QR-order-systemV3.0](https://github.com/Erkan54/QR-order-systemV3.0) deposunu kullanın.
