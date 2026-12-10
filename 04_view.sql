/* ============================================================================
   BERKAS 04_view.sql
   Perancangan View untuk Keamanan (Least Privilege) dan Abstraksi Data
   Mencakup kasus uji KU-06 dan KU-07.
   ============================================================================ */

-- ----------------------------------------------------------------------------
-- View 1: v_pegawai_publik
-- Kebutuhan : staf non-keuangan perlu melihat identitas pegawai tanpa gaji.
-- Alasan view (bukan query langsung): view menjadi lapisan pembatas kolom.
--           Hak SELECT diberikan pada view saja, sehingga kolom gaji di tabel
--           pegawai tidak pernah terbuka bagi staf_hr (least privilege).
--           Query langsung tidak bisa membatasi kolom per pengguna.
-- Performa  : view biasa tidak menyimpan data; dieksekusi sebagai query atas
--           tabel pegawai, sehingga indeks tabel dasar tetap dipakai.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_pegawai_publik AS
SELECT
    nip,
    nama_pegawai,
    kode_dept,
    kode_jabatan
FROM pegawai;

-- ----------------------------------------------------------------------------
-- View 2: v_ringkasan_departemen
-- Kebutuhan : ringkasan jumlah pegawai, total gaji, dan rata-rata gaji per
--           departemen, termasuk departemen tanpa pegawai.
-- Alasan view : agregasi dengan JOIN ditulis sekali dan dipakai ulang oleh
--           laporan lain tanpa mengulang query yang panjang (abstraksi).
--           LEFT JOIN menjaga departemen kosong tetap tampil dengan jumlah 0;
--           COALESCE mengganti NULL hasil agregat menjadi 0.
-- Performa  : agregasi dihitung ulang setiap view dibaca. Bila dibaca sangat
--           sering pada data besar, materialized view dapat dipertimbangkan
--           (perlu REFRESH MATERIALIZED VIEW setiap data pegawai berubah).
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_ringkasan_departemen AS
SELECT
    d.kode_dept,
    d.nama_dept,
    d.lokasi_dept,
    COUNT(p.nip) AS jumlah_pegawai,
    COALESCE(SUM(p.gaji), 0) AS total_gaji,
    ROUND(COALESCE(AVG(p.gaji), 0), 2) AS rata_rata_gaji
FROM departemen d
LEFT JOIN pegawai p ON d.kode_dept = p.kode_dept
GROUP BY d.kode_dept, d.nama_dept, d.lokasi_dept;

/* ============================================================================
   ANALISIS SIFAT UPDATABLE VIEW
   1. v_pegawai_publik -> UPDATABLE (otomatis di PostgreSQL)
      - Hanya satu tabel dasar (pegawai) pada FROM.
      - Tanpa DISTINCT, GROUP BY, HAVING, LIMIT, OFFSET, UNION, fungsi agregat,
        atau window function.
      - Tiap kolom memetakan 1-ke-1 ke kolom pegawai (termasuk PK nip).
   2. v_ringkasan_departemen -> TIDAK UPDATABLE (read-only)
      - Memakai JOIN dua tabel, GROUP BY, dan agregat COUNT/SUM/AVG.
      - Perubahan pada nilai agregat tidak dapat dipetakan balik ke baris
        tunggal di tabel dasar.
   ============================================================================ */

-- ============================================================================
-- KU-06: hasil v_ringkasan_departemen identik dengan query agregasi aslinya
-- Hasil yang diharapkan: 5 baris pertama sesuai rekap per departemen
-- (D01 2007 pegawai, D02 2006, D03 2006, D04 2007, D05 2004), dan query EXCEPT
-- di bawah mengembalikan 0 baris.
-- ============================================================================
SELECT
    kode_dept,
    nama_dept,
    lokasi_dept,
    jumlah_pegawai,
    total_gaji,
    rata_rata_gaji
FROM v_ringkasan_departemen
ORDER BY kode_dept;

-- Selisih view terhadap query asli (harus 0 baris). Dibuat dua arah agar
-- baris yang hanya ada di salah satu sisi juga terdeteksi.
(
    SELECT kode_dept, nama_dept, lokasi_dept, jumlah_pegawai, total_gaji, rata_rata_gaji
    FROM v_ringkasan_departemen
    EXCEPT
    SELECT
        d.kode_dept,
        d.nama_dept,
        d.lokasi_dept,
        COUNT(p.nip),
        COALESCE(SUM(p.gaji), 0),
        ROUND(COALESCE(AVG(p.gaji), 0), 2)
    FROM departemen d
    LEFT JOIN pegawai p ON d.kode_dept = p.kode_dept
    GROUP BY d.kode_dept, d.nama_dept, d.lokasi_dept
)
UNION ALL
(
    SELECT
        d.kode_dept,
        d.nama_dept,
        d.lokasi_dept,
        COUNT(p.nip),
        COALESCE(SUM(p.gaji), 0),
        ROUND(COALESCE(AVG(p.gaji), 0), 2)
    FROM departemen d
    LEFT JOIN pegawai p ON d.kode_dept = p.kode_dept
    GROUP BY d.kode_dept, d.nama_dept, d.lokasi_dept
    EXCEPT
    SELECT kode_dept, nama_dept, lokasi_dept, jumlah_pegawai, total_gaji, rata_rata_gaji
    FROM v_ringkasan_departemen
);

-- ============================================================================
-- KU-07: pembuktian empiris updatable view
-- ============================================================================
-- A. UPDATE melalui v_pegawai_publik -> BERHASIL dan tembus ke tabel pegawai
UPDATE v_pegawai_publik
SET nama_pegawai = 'Budi Santoso, M.Kom.'
WHERE nip = 'P001';

SELECT nip, nama_pegawai FROM pegawai WHERE nip = 'P001';

-- Kembalikan nama semula agar data konsisten
UPDATE v_pegawai_publik
SET nama_pegawai = 'Budi Santoso'
WHERE nip = 'P001';

-- B. UPDATE melalui v_ringkasan_departemen -> GAGAL
-- Dibungkus blok DO agar galat sebenarnya tercetak sebagai NOTICE dan skrip
-- berlanjut. Bila UPDATE justru berhasil, skrip dihentikan.
DO $$
DECLARE
    v_gagal boolean := false;
BEGIN
    BEGIN
        EXECUTE $q$UPDATE v_ringkasan_departemen
                    SET lokasi_dept = 'Semarang'
                    WHERE kode_dept = 'D01'$q$;
    EXCEPTION WHEN OTHERS THEN
        v_gagal := true;
        RAISE NOTICE 'KU-07 B DITOLAK sesuai harapan (SQLSTATE %): %', SQLSTATE, SQLERRM;
    END;
    IF NOT v_gagal THEN
        RAISE EXCEPTION 'KU-07 B GAGAL: UPDATE pada view agregat tidak ditolak';
    END IF;
END
$$;

/* Galat yang lazim muncul pada PostgreSQL untuk percobaan B (salin pesan
   aktual dari output/04_view.txt setelah menjalankan skrip):
     cannot update view "v_ringkasan_departemen"
     DETAIL: Views containing GROUP BY are not automatically updatable.
   Analisis penyebab: view mengandung JOIN, GROUP BY, dan fungsi agregat
   sehingga tidak ada pemetaan 1-ke-1 ke baris tunggal tabel dasar. Agar bisa
   diubah, diperlukan trigger INSTEAD OF UPDATE secara eksplisit. */
