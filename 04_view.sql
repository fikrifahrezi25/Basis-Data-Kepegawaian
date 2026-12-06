/* ============================================================================
   BERKAS 04_view.sql
   Perancangan View untuk Keamanan (Least Privilege) dan Abstraksi Data
   Mencakup kasus uji KU-06 dan KU-07.
   ============================================================================ */

-- 1. View Keamanan (Least Privilege): Menyembunyikan kolom sensitif `gaji`
CREATE OR REPLACE VIEW v_pegawai_publik AS
SELECT
    nip,
    nama_pegawai,
    kode_dept,
    kode_jabatan
FROM pegawai;

-- 2. View Abstraksi & Agregasi: Ringkasan statistik per departemen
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
   1. v_pegawai_publik -> TERMASUK UPDATABLE VIEW (Secara Otomatis oleh PostgreSQL)
      Alasan:
      - Hanya merujuk pada tepat satu tabel dasar (`pegawai`) pada klausa FROM.
      - Tidak mengandung klausa DISTINCT, GROUP BY, HAVING, LIMIT, OFFSET, UNION,
        atau fungsi agregat / window function.
      - Setiap kolom pada view memetakan 1-ke-1 ke kolom asli di tabel `pegawai`
        (termasuk Primary Key `nip`), dan kolom yang tidak disertakan (`gaji`)
        tidak melanggar aturan penyisipan jika hanya dilakukan operasi UPDATE.

   2. v_ringkasan_departemen -> BUKAN UPDATABLE VIEW (Read-Only View)
      Alasan:
      - Menggunakan operasi JOIN antara tabel `departemen` dan `pegawai`.
      - Menggunakan klausa GROUP BY serta fungsi agregasi (COUNT, SUM, AVG).
      - Secara matematis, DBMS tidak dapat memetakan balik perubahan pada nilai
        agregat (misal mengubah `rata_rata_gaji`) ke baris individu di tabel dasar.
   ============================================================================ */

-- ============================================================================
-- KASUS UJI KU-06: Verifikasi identitas hasil v_ringkasan_departemen
-- ============================================================================
SELECT * FROM v_ringkasan_departemen ORDER BY kode_dept;

-- Bukti bahwa tidak ada selisih baris (0 rows returned) antara view & query asli:
(
    SELECT * FROM v_ringkasan_departemen
    EXCEPT
    SELECT
        d.kode_dept,
        d.nama_dept,
        d.lokasi_dept,
        COUNT(p.nip) AS jumlah_pegawai,
        COALESCE(SUM(p.gaji), 0) AS total_gaji,
        ROUND(COALESCE(AVG(p.gaji), 0), 2) AS rata_rata_gaji
    FROM departemen d
    LEFT JOIN pegawai p ON d.kode_dept = p.kode_dept
    GROUP BY d.kode_dept, d.nama_dept, d.lokasi_dept
);


-- ============================================================================
-- KASUS UJI KU-07: Pembuktian Empiris Updatable View
-- ============================================================================
-- A. Percobaan UPDATE melalui v_pegawai_publik -> BERHASIL
UPDATE v_pegawai_publik
SET nama_pegawai = 'Budi Santoso, M.Kom.'
WHERE nip = 'P001';

-- Verifikasi perubahan tembus hingga ke tabel induk `pegawai`:
SELECT nip, nama_pegawai FROM pegawai WHERE nip = 'P001';

-- Kembalikan nama semula agar konsisten:
UPDATE v_pegawai_publik
SET nama_pegawai = 'Budi Santoso'
WHERE nip = 'P001';

/* B. Percobaan UPDATE melalui v_ringkasan_departemen -> GAGAL
   Perintah uji yang dijalankan:
   UPDATE v_ringkasan_departemen
   SET lokasi_dept = 'Semarang'
   WHERE kode_dept = 'D01';

   Pesan Galat PostgreSQL yang muncul:
   ERROR:  cannot update view "v_ringkasan_departemen"
   DETAIL:  Views containing GROUP BY are not automatically updatable.
   HINT:  To enable updating the view, provide an INSTEAD OF UPDATE trigger or an unconditional ON UPDATE DO INSTEAD rule.

   Analisis Penyebab:
   PostgreSQL menolak operasi DML langsung karena view mengandung klausa GROUP BY,
   JOIN multi-tabel, dan fungsi agregasi sehingga tidak memiliki pemetaan 1-ke-1
   ke baris tunggal tabel dasar. Untuk membuatnya dapat diubah, diperlukan trigger
   INSTEAD OF UPDATE secara eksplisit.
*/
