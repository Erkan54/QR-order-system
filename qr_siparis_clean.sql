-- =========================================
-- QR SİPARİŞ SİSTEMİ — TAM & TEMİZ KURULUM
-- =========================================
DROP DATABASE IF EXISTS qr_siparis;
CREATE DATABASE qr_siparis CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE qr_siparis;

-- 1) KATEGORİLER
CREATE TABLE kategoriler (
  kategori_id   INT AUTO_INCREMENT PRIMARY KEY,
  kategori_adi  VARCHAR(100) NOT NULL,
  UNIQUE KEY uk_kategori_adi (kategori_adi)
) ENGINE=InnoDB;

-- 2) ÜRÜNLER (stok = yalnızca boolean: tukendi)
CREATE TABLE urunler (
  urun_id     INT AUTO_INCREMENT PRIMARY KEY,
  kategori_id INT NOT NULL,
  urun_adi    VARCHAR(255) NOT NULL,
  aciklama    TEXT,
  fiyat       DECIMAL(10,2) NOT NULL,
  aktif       TINYINT(1) NOT NULL DEFAULT 1,
  tukendi     TINYINT(1) NOT NULL DEFAULT 0,
  CONSTRAINT fk_urun_kategori
    FOREIGN KEY (kategori_id) REFERENCES kategoriler(kategori_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT ck_urun_fiyat CHECK (fiyat >= 0),
  UNIQUE KEY uk_kategori_urun (kategori_id, urun_adi)
) ENGINE=InnoDB;

-- 3) MASALAR
CREATE TABLE masalar (
  masa_id  INT AUTO_INCREMENT PRIMARY KEY,
  masa_no  VARCHAR(20) NOT NULL,
  qr_kod   VARCHAR(255),
  UNIQUE KEY uk_masa_no (masa_no)
) ENGINE=InnoDB;

-- 4) PERSONEL
CREATE TABLE kullanicilar (
  id             INT AUTO_INCREMENT PRIMARY KEY,
  kullanici_adi  VARCHAR(100) NOT NULL,
  sifre_hash     VARCHAR(255) NOT NULL,
  rol            ENUM('admin','garson','mutfak') NOT NULL DEFAULT 'garson',
  UNIQUE KEY uk_kullanici_adi (kullanici_adi)
) ENGINE=InnoDB;

-- 5) MÜŞTERİLER
CREATE TABLE musteriler (
  musteri_id   INT AUTO_INCREMENT PRIMARY KEY,
  ad_soyad     VARCHAR(100) NOT NULL,
  email        VARCHAR(100) UNIQUE,
  telefon      VARCHAR(20),
  sifre_hash   VARCHAR(255) NOT NULL,
  puan         INT NOT NULL DEFAULT 0,   -- her sipariş +1
  kayit_tarih  DATETIME DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- 6) KAMPANYALAR (MySQL 8: tür doğrulaması trigger'da yapılacak)
CREATE TABLE kampanyalar (
  kampanya_id     INT AUTO_INCREMENT PRIMARY KEY,
  ad              VARCHAR(100) NOT NULL,
  gerekli_puan    INT NOT NULL,   -- UI: "Gerekli Puan"
  tur             VARCHAR(20) NOT NULL DEFAULT 'ucretsiz_urun', -- 'ucretsiz_urun' | 'yuzde_indirim' | 'tutar_indirim'
  odul_urun_id    INT NULL,       -- ucretsiz_urun için
  indirim_oran    DECIMAL(5,2)  DEFAULT NULL,  -- yüzde (0-100]
  indirim_tutar   DECIMAL(10,2) DEFAULT NULL,  -- sabit tutar (>0)
  odul_aciklama   VARCHAR(255),
  aktif           TINYINT(1) DEFAULT 1,
  olusturma_tarih DATETIME DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_kampanya_odul FOREIGN KEY (odul_urun_id)
    REFERENCES urunler(urun_id)
    ON UPDATE CASCADE ON DELETE SET NULL,
  CONSTRAINT ck_oran  CHECK (indirim_oran  IS NULL OR (indirim_oran  > 0 AND indirim_oran  <= 100)),
  CONSTRAINT ck_tutar CHECK (indirim_tutar IS NULL OR (indirim_tutar > 0))
) ENGINE=InnoDB;

-- 7) MÜŞTERİ KAMPANYA HAKLARI (çoklu hak, harcanabilir)
CREATE TABLE musteri_kampanya_haklari (
  hak_id              INT AUTO_INCREMENT PRIMARY KEY,
  musteri_id          INT NOT NULL,
  kampanya_id         INT NOT NULL,
  kazanma_tarih       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  kullanildi          TINYINT(1) NOT NULL DEFAULT 0,
  kullanma_tarih      DATETIME NULL,
  kullanilan_siparis_id INT NULL,
  CONSTRAINT fk_mkh_musteri  FOREIGN KEY (musteri_id)  REFERENCES musteriler(musteri_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_mkh_kampanya FOREIGN KEY (kampanya_id) REFERENCES kampanyalar(kampanya_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  KEY ix_mkh_musteri_kampanya (musteri_id, kampanya_id, kullanildi)
) ENGINE=InnoDB;

-- 8) SİPARİŞLER
CREATE TABLE siparisler (
  siparis_id   INT AUTO_INCREMENT PRIMARY KEY,
  masa_id      INT NOT NULL,
  musteri_id   INT NULL,  -- anonim siparişlerde NULL
  durum        ENUM('Hazırlanıyor','Hazır','Teslim Edildi','İptal') NOT NULL DEFAULT 'Hazırlanıyor',
  tarih        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  toplam_tutar DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  CONSTRAINT fk_siparis_masa     FOREIGN KEY (masa_id)    REFERENCES masalar(masa_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_siparis_musteri  FOREIGN KEY (musteri_id) REFERENCES musteriler(musteri_id)
    ON UPDATE CASCADE ON DELETE SET NULL,
  KEY ix_siparis_masa_durum (masa_id, durum),
  KEY ix_siparis_tarih (tarih)
) ENGINE=InnoDB;

-- 9) SİPARİŞ ÜRÜNLERİ (fiyat snapshot)
CREATE TABLE siparis_urunleri (
  id          INT AUTO_INCREMENT PRIMARY KEY,
  siparis_id  INT NOT NULL,
  urun_id     INT NOT NULL,
  adet        INT NOT NULL DEFAULT 1,
  tutar       DECIMAL(10,2) DEFAULT NULL,
  CONSTRAINT fk_su_siparis FOREIGN KEY (siparis_id) REFERENCES siparisler(siparis_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_su_urun   FOREIGN KEY (urun_id)   REFERENCES urunler(urun_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT ck_su_adet CHECK (adet > 0),
  KEY ix_su_siparis (siparis_id),
  KEY ix_su_urun (urun_id)
) ENGINE=InnoDB;

-- 10) MÜŞTERİ-SİPARİŞ EŞLEŞME (analitik)
CREATE TABLE musteri_siparisleri (
  id         INT AUTO_INCREMENT PRIMARY KEY,
  musteri_id INT NOT NULL,
  siparis_id INT NOT NULL,
  tarih      DATETIME DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_ms_musteri FOREIGN KEY (musteri_id) REFERENCES musteriler(musteri_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_ms_siparis FOREIGN KEY (siparis_id) REFERENCES siparisler(siparis_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  UNIQUE KEY uk_musteri_siparis (musteri_id, siparis_id)
) ENGINE=InnoDB;

-- 11) SİPARİŞE UYGULANAN KAMPANYALAR (indirim snapshot)
CREATE TABLE siparis_kampanyalari (
  id                INT AUTO_INCREMENT PRIMARY KEY,
  siparis_id        INT NOT NULL,
  kampanya_id       INT NOT NULL,
  hak_id            INT NULL,
  etkilenen_urun_id INT NULL,               -- ucretsiz_urun için
  indirim_tutar     DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  aciklama          VARCHAR(255),
  CONSTRAINT fk_sk_siparis  FOREIGN KEY (siparis_id)  REFERENCES siparisler(siparis_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_sk_kampanya FOREIGN KEY (kampanya_id) REFERENCES kampanyalar(kampanya_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_sk_hak      FOREIGN KEY (hak_id)      REFERENCES musteri_kampanya_haklari(hak_id)
    ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

-- 12) GÜN SONU ARŞİV (patron ekranı)
CREATE TABLE arsiv (
  id INT AUTO_INCREMENT PRIMARY KEY,
  siparis_id INT NOT NULL,
  masa_no VARCHAR(20) NOT NULL,
  toplam_tutar DECIMAL(10,2) NOT NULL,
  arsiv_tarih DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX ix_arsiv_tarih (arsiv_tarih)
) ENGINE=InnoDB;

-- =========================================
-- HESAPLAMA / TRIGGER / PROCEDURE
-- =========================================
DELIMITER $$

-- 12.a) Satır tutarı = adet * ürün.fiyat
CREATE FUNCTION fn_satir_tutar_hesapla(p_urun_id INT, p_adet INT)
RETURNS DECIMAL(10,2)
DETERMINISTIC
BEGIN
  DECLARE v DECIMAL(10,2);
  SELECT fiyat INTO v FROM urunler WHERE urun_id = p_urun_id;
  RETURN IFNULL(v,0) * IFNULL(p_adet,0);
END$$

-- 12.b) Sipariş toplamı = satırlar - indirimler
CREATE PROCEDURE sp_siparis_toplam_guncelle(IN p_siparis_id INT)
BEGIN
  DECLARE v_ara DECIMAL(10,2) DEFAULT 0;
  DECLARE v_ind DECIMAL(10,2) DEFAULT 0;

  SELECT IFNULL(SUM(IFNULL(tutar,0)),0) INTO v_ara
  FROM siparis_urunleri
  WHERE siparis_id = p_siparis_id;

  SELECT IFNULL(SUM(IFNULL(indirim_tutar,0)),0) INTO v_ind
  FROM siparis_kampanyalari
  WHERE siparis_id = p_siparis_id;

  UPDATE siparisler
  SET toplam_tutar = v_ara - v_ind
  WHERE siparis_id = p_siparis_id;

  -- güvence: satır kalmadıysa 0
  UPDATE siparisler
  SET toplam_tutar = 0.00
  WHERE siparis_id = p_siparis_id
    AND NOT EXISTS (SELECT 1 FROM siparis_urunleri su WHERE su.siparis_id = p_siparis_id);
END$$

-- 12.c) Ürün eklenmeden önce: tükendi/pasif kontrol + tutar (BEFORE INSERT)
CREATE TRIGGER trg_su_bi
BEFORE INSERT ON siparis_urunleri
FOR EACH ROW
BEGIN
  DECLARE v_tukendi TINYINT;
  DECLARE v_aktif   TINYINT;
  SELECT tukendi, aktif INTO v_tukendi, v_aktif FROM urunler WHERE urun_id = NEW.urun_id;
  IF v_tukendi = 1 OR v_aktif = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ürün tükendi veya pasif.';
  END IF;
  SET NEW.tutar = fn_satir_tutar_hesapla(NEW.urun_id, NEW.adet);
END$$

-- 12.d) Ürün/adet değişirse aynı kontroller + tutar (BEFORE UPDATE)
CREATE TRIGGER trg_su_bu
BEFORE UPDATE ON siparis_urunleri
FOR EACH ROW
BEGIN
  DECLARE v_t2 TINYINT DEFAULT 0;
  DECLARE v_a2 TINYINT DEFAULT 0;

  IF (NEW.urun_id <> OLD.urun_id) OR (NEW.adet <> OLD.adet) THEN
    SELECT tukendi, aktif INTO v_t2, v_a2
    FROM urunler WHERE urun_id = NEW.urun_id;

    IF v_t2 = 1 OR v_a2 = 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ürün tükendi veya pasif.';
    END IF;

    SET NEW.tutar = fn_satir_tutar_hesapla(NEW.urun_id, NEW.adet);
  END IF;
END$$

-- 12.e) Toplam güncelle (AFTER INSERT/UPDATE/DELETE)
CREATE TRIGGER trg_su_ai AFTER INSERT ON siparis_urunleri
FOR EACH ROW BEGIN CALL sp_siparis_toplam_guncelle(NEW.siparis_id); END$$

CREATE TRIGGER trg_su_au AFTER UPDATE ON siparis_urunleri
FOR EACH ROW BEGIN CALL sp_siparis_toplam_guncelle(NEW.siparis_id); END$$

CREATE TRIGGER trg_su_ad AFTER DELETE ON siparis_urunleri
FOR EACH ROW BEGIN CALL sp_siparis_toplam_guncelle(OLD.siparis_id); END$$

-- 12.f) Kampanya satırı doğrulama (CHECK yerine güvenli trigger)
CREATE TRIGGER trg_kampanya_bi
BEFORE INSERT ON kampanyalar
FOR EACH ROW
BEGIN
  IF NEW.tur = 'ucretsiz_urun' AND NEW.odul_urun_id IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ucretsiz_urun için odul_urun_id zorunlu.';
  END IF;

  IF NEW.tur = 'yuzde_indirim' AND (NEW.indirim_oran IS NULL OR NEW.indirim_oran <= 0 OR NEW.indirim_oran > 100) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'yuzde_indirim için indirim_oran (0-100] zorunlu.';
  END IF;

  IF NEW.tur = 'tutar_indirim' AND (NEW.indirim_tutar IS NULL OR NEW.indirim_tutar <= 0) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'tutar_indirim için indirim_tutar (>0) zorunlu.';
  END IF;
END$$

CREATE TRIGGER trg_kampanya_bu
BEFORE UPDATE ON kampanyalar
FOR EACH ROW
BEGIN
  IF NEW.tur = 'ucretsiz_urun' AND NEW.odul_urun_id IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ucretsiz_urun için odul_urun_id zorunlu.';
  END IF;

  IF NEW.tur = 'yuzde_indirim' AND (NEW.indirim_oran IS NULL OR NEW.indirim_oran <= 0 OR NEW.indirim_oran > 100) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'yuzde_indirim için indirim_oran (0-100] zorunlu.';
  END IF;

  IF NEW.tur = 'tutar_indirim' AND (NEW.indirim_tutar IS NULL OR NEW.indirim_tutar <= 0) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'tutar_indirim için indirim_tutar (>0) zorunlu.';
  END IF;
END$$

-- 12.g) Sipariş müşteriyle eşleşince: puan + hak (her gerekli_puan'da 1 hak)
CREATE TRIGGER trg_musteri_puan_ai
AFTER INSERT ON musteri_siparisleri
FOR EACH ROW
BEGIN
  DECLARE v_puan INT;
  UPDATE musteriler SET puan = puan + 1 WHERE musteri_id = NEW.musteri_id;
  SELECT puan INTO v_puan FROM musteriler WHERE musteri_id = NEW.musteri_id;

  INSERT INTO musteri_kampanya_haklari (musteri_id, kampanya_id)
  SELECT NEW.musteri_id, k.kampanya_id
  FROM kampanyalar k
  WHERE k.aktif = 1 AND k.gerekli_puan > 0
    AND MOD(v_puan, k.gerekli_puan) = 0;
END$$

-- 12.h) Kampanya uygula: hak tüket + indirim yaz + toplam güncelle
CREATE PROCEDURE sp_kampanya_uygula(
  IN p_musteri_id INT,
  IN p_siparis_id INT,
  IN p_kampanya_id INT,
  IN p_urun_id INT   -- ucretsiz_urun'da opsiyonel; NULL ise kampanyanın odul_urun_id'si kullanılır
)
BEGIN
  DECLARE v_tur VARCHAR(20);
  DECLARE v_odul_urun INT;
  DECLARE v_oran DECIMAL(5,2);
  DECLARE v_tutar DECIMAL(10,2);
  DECLARE v_hak_id INT;
  DECLARE v_ind DECIMAL(10,2);
  DECLARE v_fiyat DECIMAL(10,2);

  -- sipariş gerçekten bu müşteriye mi ait?
  IF NOT EXISTS (SELECT 1 FROM siparisler WHERE siparis_id=p_siparis_id AND musteri_id=p_musteri_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Kampanya sadece girişli müşterinin siparişinde kullanılabilir.';
  END IF;

  -- kullanılmamış hak al
  SELECT hak_id INTO v_hak_id
  FROM musteri_kampanya_haklari
  WHERE musteri_id = p_musteri_id AND kampanya_id = p_kampanya_id AND kullanildi = 0
  ORDER BY kazanma_tarih ASC LIMIT 1;

  IF v_hak_id IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Kullanılabilir kampanya hakkı yok.';
  END IF;

  -- kampanya detayları
  SELECT tur, odul_urun_id, indirim_oran, indirim_tutar
    INTO v_tur, v_odul_urun, v_oran, v_tutar
  FROM kampanyalar
  WHERE kampanya_id = p_kampanya_id AND aktif = 1;

  IF v_tur IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Kampanya pasif veya bulunamadı.';
  END IF;

  -- indirim hesapla ve uygula
  IF v_tur = 'ucretsiz_urun' THEN
    IF p_urun_id IS NULL THEN
      SET p_urun_id = v_odul_urun;
    END IF;
    SELECT fiyat INTO v_fiyat FROM urunler WHERE urun_id = p_urun_id;
    SET v_ind = v_fiyat;
    INSERT INTO siparis_kampanyalari (siparis_id, kampanya_id, hak_id, etkilenen_urun_id, indirim_tutar, aciklama)
    VALUES (p_siparis_id, p_kampanya_id, v_hak_id, p_urun_id, v_ind, 'Kampanya: 1 adet ücretsiz');

  ELSEIF v_tur = 'yuzde_indirim' THEN
    SELECT IFNULL(SUM(tutar),0) INTO v_ind FROM siparis_urunleri WHERE siparis_id = p_siparis_id;
    SET v_ind = ROUND(v_ind * (v_oran/100.0), 2);
    INSERT INTO siparis_kampanyalari (siparis_id, kampanya_id, hak_id, indirim_tutar, aciklama)
    VALUES (p_siparis_id, p_kampanya_id, v_hak_id, v_ind, CONCAT('Kampanya: %', v_oran, ' indirim'));

  ELSEIF v_tur = 'tutar_indirim' THEN
    SET v_ind = v_tutar;
    INSERT INTO siparis_kampanyalari (siparis_id, kampanya_id, hak_id, indirim_tutar, aciklama)
    VALUES (p_siparis_id, p_kampanya_id, v_hak_id, v_ind, 'Kampanya: tutar indirimi');
  END IF;

  -- hak tüket + toplam güncelle
  UPDATE musteri_kampanya_haklari
  SET kullanildi = 1, kullanma_tarih = NOW(), kullanilan_siparis_id = p_siparis_id
  WHERE hak_id = v_hak_id;

  CALL sp_siparis_toplam_guncelle(p_siparis_id);
END$$

DELIMITER ;

-- =========================================
-- GÖRÜNÜMLER
-- =========================================
CREATE OR REPLACE VIEW v_menu AS
SELECT k.kategori_adi, u.urun_id, u.urun_adi, u.aciklama, u.fiyat
FROM urunler u
JOIN kategoriler k ON k.kategori_id = u.kategori_id
WHERE u.aktif = 1 AND u.tukendi = 0
ORDER BY k.kategori_adi, u.urun_adi;

CREATE OR REPLACE VIEW v_kampanya_gecmis AS
SELECT mkh.musteri_id, k.ad AS kampanya, mkh.kazanma_tarih AS tarih, 'Kazandı' AS durum
FROM musteri_kampanya_haklari mkh
JOIN kampanyalar k ON k.kampanya_id = mkh.kampanya_id
UNION ALL
SELECT mkh.musteri_id, k.ad AS kampanya, mkh.kullanma_tarih AS tarih, 'Kullanıldı' AS durum
FROM musteri_kampanya_haklari mkh
JOIN kampanyalar k ON k.kampanya_id = mkh.kampanya_id
WHERE mkh.kullanildi = 1;

-- =========================================
-- SEED VERİLER
-- =========================================
INSERT INTO kategoriler (kategori_adi) VALUES
('Tatlı'), ('Kahve'), ('Çay'), ('İçecek'), ('Milkshake'), ('Bubble Tea'), ('Kokteyl');

INSERT INTO urunler (kategori_id, urun_adi, aciklama, fiyat) VALUES
-- Tatlılar (1)
(1,'Antep Fıstıklı Dondurmalı Pasta','Bisküvi & hindistan cevizli taban, Maraş dondurması, kavrulmuş fıstık, çikolata sos',120.00),
(1,'San Sebastian Cheesecake','Çikolata sos ile',110.00),
(1,'Elma, Ceviz & Tarçınlı Ilık Kek','Karamel sos + sütlü dondurma',95.00),
(1,'Limonlu Cheesecake','Taze limon kremalı',100.00),
(1,'Dubai Tart','Kadayıf & antep fıstığı, çikolata ganaj',115.00),
(1,'Beyaz Çikolata & Frambuazlı Cheesecake','Çilekli sos ile',105.00),
(1,'Çilekli Tart','Taze çilekli tart',90.00),
(1,'Lotus Cheesecake','Lotus kreması ve karamel',110.00),
(1,'Hurmalı Brownie','Badem unlu, hurmalı',95.00),
(1,'Portakallı & Havuçlu Islak Kek','Krem peynirli krema',85.00),
(1,'Kestaneli & Kahveli Cheesecake','Kestane püresi + kahve kreması',120.00),
(1,'The House Pasta','Frambuaz + bitter ıslak kek',115.00),
(1,'Tiramisu','Klasik mascarpone kremalı',100.00),
(1,'Beyaz Parça Çikolatalı Brownie','Sütlü dondurma ile',100.00),
(1,'Sütlü Dondurma (1 Top)','Sütlü veya çikolatalı',40.00),

-- Kahveler (2)
(2,'Espresso','Yoğun shot',50.00),
(2,'Double Espresso','İki shot',70.00),
(2,'Americano','Espresso + sıcak su',60.00),
(2,'Cappuccino','Espresso + süt köpüğü',75.00),
(2,'Caffe Latte','Espresso + süt',75.00),
(2,'Caffe Mocha','Espresso, süt, çikolata',80.00),
(2,'Türk Kahvesi','Klasik',55.00),
(2,'Sakızlı Türk Kahvesi','Sakız aromalı',60.00),
(2,'Affogato','Double espresso, dondurma, rulokat',95.00),
(2,'Iced Latte','Karamel / Vanilya / Fındık / Hindistan Cevizi',85.00),

-- Çaylar (3)
(3,'Demleme Çay','Taze demlenmiş siyah çay',40.00),
(3,'Earl Grey','Bergamot aromalı',45.00),
(3,'Antioksidan Zeytin Yaprağı Çayı','Doğal karışım',50.00),
(3,'Taze Zencefilli Ihlamur Çayı','Taze zencefil ile',45.00),
(3,'Yeşil Çay','Klasik',45.00),
(3,'Adaçayı / Papatya / Melisa','Bitki çayı seçeneği',40.00),

-- Soğuk İçecekler (4)
(4,'Ahududu & Hibiscus Buzlu Çay','Soğuk demleme hibiskus, agave, fesleğen',65.00),
(4,'Buzlu Yaseminli Yeşil Çay','Soğuk demleme yasemin',65.00),
(4,'Cool Lime','Yeşil limon & nane mix, soda',70.00),
(4,'Şeftali & Beyaz Çay','Beyaz çay & şeftali, soda',75.00),
(4,'Very Berry','Berry & hibiskus mix, soda',75.00),

-- Milkshake (5)
(5,'Çikolatalı Muzlu Milkshake','Çikolata sosu, muz, süt, dondurma',90.00),
(5,'Muzlu Çilekli Milkshake','Çilek, muz, dondurma, süt',90.00),

-- Bubble Tea (6)
(6,'Happy Bubble Iced Tea','Çarkıfelek & kayısı, soğuk yeşil çay',90.00),
(6,'Mystic Bubbles Iced Tea','Egzotik meyveli bitki çayı',90.00),

-- Alkolsüz Kokteyller (7)
(7,'Alkolsüz Mojito','Yeşil limon, nane, soda',80.00),
(7,'Alkolsüz Çilekli Mojito','Çilek, nane, soda',85.00),
(7,'Cool Lime Kokteyl','Nane ve lime şurubu',75.00);

-- MASALAR
INSERT INTO masalar (masa_no, qr_kod) VALUES
('masa1','QR001'),('masa2','QR002'),('masa3','QR003'),('masa4','QR004'),('masa5','QR005');

-- ÖRNEK KAMPANYA: 5 puana 1 Espresso ücretsiz
INSERT INTO kampanyalar (ad, gerekli_puan, tur, odul_aciklama, odul_urun_id, aktif)
VALUES (
  '5 kahve alana 1 kahve bedava',
  5,
  'ucretsiz_urun',
  'Sonraki kahve ücretsiz (1 adet)',
  (SELECT u.urun_id FROM urunler u
     JOIN kategoriler k ON k.kategori_id=u.kategori_id
   WHERE k.kategori_adi='Kahve' AND u.urun_adi='Espresso'
   LIMIT 1),
  1
);
