-- HEDİYE ÜRÜN TUTAR = 0 KALSIN DÜZELTME PATCHİ
-- (siparis_urunleri tetikleyicileri: sadece NEW.tutar NULL ise hesapla)

USE qr_siparis;
DELIMITER $$

DROP TRIGGER IF EXISTS trg_su_bi $$
CREATE TRIGGER trg_su_bi
BEFORE INSERT ON siparis_urunleri
FOR EACH ROW
BEGIN
  DECLARE v_tukendi TINYINT;
  DECLARE v_aktif   TINYINT;

  SELECT tukendi, aktif INTO v_tukendi, v_aktif
  FROM urunler WHERE urun_id = NEW.urun_id;

  IF v_tukendi = 1 OR v_aktif = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ürün tükendi veya pasif.';
  END IF;

  -- Sadece tutar NULL ise hesapla; 0 gibi verilen değerleri KORU
  IF NEW.tutar IS NULL THEN
    SET NEW.tutar = fn_satir_tutar_hesapla(NEW.urun_id, NEW.adet);
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_su_bu $$
CREATE TRIGGER trg_su_bu
BEFORE UPDATE ON siparis_urunleri
FOR EACH ROW
BEGIN
  DECLARE v_t2 TINYINT DEFAULT 0;
  DECLARE v_a2 TINYINT DEFAULT 0;

  -- Ürün değişirse yine stok/aktif kontrolü yap
  IF (NEW.urun_id <> OLD.urun_id) THEN
    SELECT tukendi, aktif INTO v_t2, v_a2
    FROM urunler WHERE urun_id = NEW.urun_id;
    IF v_t2 = 1 OR v_a2 = 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ürün tükendi veya pasif.';
    END IF;
  END IF;

  -- urun_id/adet değiştiyse ve TUTAR BİLİNÇLİ VERİLMEMİŞSE (NULL) yeniden hesapla
  IF ((NEW.urun_id <> OLD.urun_id) OR (NEW.adet <> OLD.adet)) AND NEW.tutar IS NULL THEN
    SET NEW.tutar = fn_satir_tutar_hesapla(NEW.urun_id, NEW.adet);
  END IF;
END$$

DELIMITER ;
