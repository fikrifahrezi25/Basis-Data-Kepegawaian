/* ============================================================================
   BERKAS 06_indeks.sql
   Indeks B-Tree dan Komposit serta Analisis Rencana Eksekusi (KU-09)

   CARA PAKAI: jalankan berkas ini, lalu salin keluaran EXPLAIN ANALYZE asli
   dari output/06_indeks.txt ke blok "SALIN HASIL" di bawah. Angka rencana
   eksekusi TIDAK boleh ditulis dari perkiraan; harus dari mesin Anda sendiri.
   ============================================================================ */

-- Bersihkan indeks lama agar skrip dapat dijalankan ulang
DROP INDEX IF EXISTS idx_pegawai_gaji;
DROP INDEX IF EXISTS idx_pegawai_dept_gaji;
DROP INDEX IF EXISTS idx_pegawai_jabatan;

-- Statistik tabel dimutakhirkan sebelum pengukuran
ANALYZE pegawai;
ANALYZE departemen;

-- ============================================================================
-- TAHAP 1: RENCANA EKSEKUSI SEBELUM INDEKS
-- Empat query diukur:
--   Q1  : gaji > AVG(gaji)                          (tidak selektif, ~50% baris)
--   Q4  : agregasi per departemen                   (membaca seluruh tabel)
--   QS  : kode_dept = 'D03' AND gaji > 12000000     (SANGAT selektif, 1 baris)
--   Q2  : gaji > ALL (gaji D03)                     (pola subquery ALL)
-- ============================================================================
SELECT '=== SEBELUM INDEKS: Q1 ===' AS penanda;
EXPLAIN ANALYZE
SELECT nip, nama_pegawai, gaji
FROM pegawai
WHERE gaji > (SELECT AVG(gaji) FROM pegawai)
ORDER BY gaji DESC, nip ASC;

SELECT '=== SEBELUM INDEKS: Q4 ===' AS penanda;
EXPLAIN ANALYZE
SELECT d.kode_dept, d.nama_dept, agregat.jumlah_pegawai, agregat.total_gaji,
       ROUND(agregat.rata_gaji, 2) AS rata_gaji_dept
FROM departemen d
JOIN (
    SELECT kode_dept, COUNT(nip) AS jumlah_pegawai, SUM(gaji) AS total_gaji,
           AVG(gaji) AS rata_gaji
    FROM pegawai
    GROUP BY kode_dept
) agregat ON d.kode_dept = agregat.kode_dept
WHERE agregat.rata_gaji > (SELECT AVG(gaji) FROM pegawai)
ORDER BY agregat.rata_gaji DESC;

SELECT '=== SEBELUM INDEKS: QS (selektif) ===' AS penanda;
EXPLAIN ANALYZE
SELECT nip, nama_pegawai, gaji
FROM pegawai
WHERE kode_dept = 'D03' AND gaji > 12000000;

SELECT '=== SEBELUM INDEKS: Q2 (> ALL) ===' AS penanda;
EXPLAIN ANALYZE
SELECT p.nip, p.nama_pegawai, d.nama_dept, p.gaji
FROM pegawai p
JOIN departemen d ON p.kode_dept = d.kode_dept
WHERE p.gaji > ALL (SELECT gaji FROM pegawai WHERE kode_dept = 'D03')
ORDER BY p.gaji DESC;

-- ============================================================================
-- TAHAP 2: PEMBUATAN INDEKS
-- ============================================================================
-- 1. B-Tree tunggal pada gaji: filter rentang dan pengurutan berdasarkan gaji
CREATE INDEX idx_pegawai_gaji ON pegawai USING btree (gaji);

-- 2. Komposit (kode_dept, gaji): filter per departemen yang disertai kondisi
--    gaji, serta pencarian nilai terbesar/terkecil gaji dalam satu departemen
CREATE INDEX idx_pegawai_dept_gaji ON pegawai USING btree (kode_dept, gaji);

-- 3. B-Tree pada foreign key kode_jabatan: mempercepat JOIN ke tabel jabatan
CREATE INDEX idx_pegawai_jabatan ON pegawai USING btree (kode_jabatan);

ANALYZE pegawai;

-- ============================================================================
-- TAHAP 3: RENCANA EKSEKUSI SESUDAH INDEKS (query identik dengan tahap 1)
-- ============================================================================
SELECT '=== SESUDAH INDEKS: Q1 ===' AS penanda;
EXPLAIN ANALYZE
SELECT nip, nama_pegawai, gaji
FROM pegawai
WHERE gaji > (SELECT AVG(gaji) FROM pegawai)
ORDER BY gaji DESC, nip ASC;

SELECT '=== SESUDAH INDEKS: Q4 ===' AS penanda;
EXPLAIN ANALYZE
SELECT d.kode_dept, d.nama_dept, agregat.jumlah_pegawai, agregat.total_gaji,
       ROUND(agregat.rata_gaji, 2) AS rata_gaji_dept
FROM departemen d
JOIN (
    SELECT kode_dept, COUNT(nip) AS jumlah_pegawai, SUM(gaji) AS total_gaji,
           AVG(gaji) AS rata_gaji
    FROM pegawai
    GROUP BY kode_dept
) agregat ON d.kode_dept = agregat.kode_dept
WHERE agregat.rata_gaji > (SELECT AVG(gaji) FROM pegawai)
ORDER BY agregat.rata_gaji DESC;

SELECT '=== SESUDAH INDEKS: QS (selektif) ===' AS penanda;
EXPLAIN ANALYZE
SELECT nip, nama_pegawai, gaji
FROM pegawai
WHERE kode_dept = 'D03' AND gaji > 12000000;

SELECT '=== SESUDAH INDEKS: Q2 (> ALL) ===' AS penanda;
EXPLAIN ANALYZE
SELECT p.nip, p.nama_pegawai, d.nama_dept, p.gaji
FROM pegawai p
JOIN departemen d ON p.kode_dept = d.kode_dept
WHERE p.gaji > ALL (SELECT gaji FROM pegawai WHERE kode_dept = 'D03')
ORDER BY p.gaji DESC;
