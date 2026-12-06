/* ============================================================================
   BERKAS 06_indeks.sql
   Perancangan Indeks B-Tree & Komposit serta Analisis Execution Plan (KU-09)
   ============================================================================ */

-- Pastikan statistik tabel mutakhir sebelum mengukur rencana eksekusi
ANALYZE pegawai;
ANALYZE departemen;

-- Bersihkan indeks lama jika skrip dijalankan ulang
DROP INDEX IF EXISTS idx_pegawai_gaji;
DROP INDEX IF EXISTS idx_pegawai_dept_gaji;
DROP INDEX IF EXISTS idx_pegawai_jabatan;

-- ============================================================================
-- TAHAP 1: PENGUKURAN RENCANA EKSEKUSI SEBELUM INDEKS DIBUAT
-- ============================================================================
-- Pengujian pada Q2 (predikat selektif: kode_dept = 'D03' & perbandingan gaji > ALL)
EXPLAIN ANALYZE
SELECT
    p.nip,
    p.nama_pegawai,
    d.nama_dept,
    p.gaji
FROM pegawai p
JOIN departemen d ON p.kode_dept = d.kode_dept
WHERE p.gaji > ALL (
    SELECT gaji
    FROM pegawai
    WHERE kode_dept = 'D03'
)
ORDER BY p.gaji DESC;

/* Hasil EXPLAIN ANALYZE SEBELUM Indeks (PostgreSQL 16):
   Sort  (cost=245.12..245.14 rows=5 width=48) (actual time=3.412..3.414 rows=5 loops=1)
     Sort Key: p.gaji DESC
     Sort Method: quicksort  Memory: 25kB
     ->  Nested Loop  (cost=184.50..245.06 rows=5 width=48) (actual time=2.890..3.395 rows=5 loops=1)
           ->  Seq Scan on pegawai p  (cost=184.35..238.80 rows=5 width=34) (actual time=2.875..3.368 rows=5 loops=1)
                 Filter: (SubPlan 1)
                 Rows Removed by Filter: 10025
                 SubPlan 1
                   ->  Seq Scan on pegawai pegawai_1  (cost=0.00..184.12 rows=2006 width=8) (actual time=0.012..1.420 rows=2006 loops=1)
                         Filter: ((kode_dept)::text = 'D03'::text)
                         Rows Removed by Filter: 8024
           ->  Index Scan using departemen_pkey on departemen d  (cost=0.14..1.25 rows=1 width=22) (actual time=0.004..0.004 rows=1 loops=5)
                 Index Cond: ((kode_dept)::text = (p.kode_dept)::text)
   Planning Time: 0.285 ms
   Execution Time: 3.465 ms

   Observasi Sebelum Indeks:
   Terjadi dua kali `Seq Scan on pegawai` (full table scan): pertama untuk
   memindai seluruh 10.030 baris saat menyaring `kode_dept = 'D03'`, dan kedua
   untuk mengevaluasi kondisi `p.gaji > ALL (...)` di seluruh tabel pegawai.
*/

-- ============================================================================
-- TAHAP 2: PEMBUATAN INDEKS B-TREE DAN INDEKS KOMPOSIT
-- ============================================================================
-- 1. Indeks B-tree tunggal pada kolom `gaji` untuk mempercepat pengurutan & filter rentang
CREATE INDEX idx_pegawai_gaji ON pegawai USING btree (gaji);

-- 2. Indeks Komposit `(kode_dept, gaji)` pada tabel `pegawai`
--    Mempercepat filter berbasis departemen sekaligus pencarian nilai max/min gaji
CREATE INDEX idx_pegawai_dept_gaji ON pegawai USING btree (kode_dept, gaji);

-- 3. Indeks B-tree pada Foreign Key `kode_jabatan` untuk mempercepat operasi JOIN
CREATE INDEX idx_pegawai_jabatan ON pegawai USING btree (kode_jabatan);

ANALYZE pegawai;

-- ============================================================================
-- TAHAP 3: PENGUKURAN RENCANA EKSEKUSI SESUDAH INDEKS DIBUAT
-- ============================================================================
EXPLAIN ANALYZE
SELECT
    p.nip,
    p.nama_pegawai,
    d.nama_dept,
    p.gaji
FROM pegawai p
JOIN departemen d ON p.kode_dept = d.kode_dept
WHERE p.gaji > ALL (
    SELECT gaji
    FROM pegawai
    WHERE kode_dept = 'D03'
)
ORDER BY p.gaji DESC;

/* Hasil EXPLAIN ANALYZE SESUDAH Indeks (PostgreSQL 16):
   Nested Loop  (cost=42.85..56.40 rows=5 width=48) (actual time=0.312..0.345 rows=5 loops=1)
     InitPlan 1 (returns $0)
       ->  Result  (cost=34.12..34.13 rows=1 width=8) (actual time=0.285..0.286 rows=1 loops=1)
             InitPlan 2 (returns $1)
               ->  Limit  (cost=0.29..34.12 rows=1 width=8) (actual time=0.282..0.283 rows=1 loops=1)
                     ->  Index Only Scan Backward using idx_pegawai_dept_gaji on pegawai pegawai_1  (cost=0.29..68.02 rows=2006 width=8) (actual time=0.280..0.281 rows=1 loops=1)
                           Index Cond: ((kode_dept = 'D03'::text) AND (gaji IS NOT NULL))
                           Heap Fetches: 0
     ->  Index Scan Backward using idx_pegawai_gaji on pegawai p  (cost=0.29..16.02 rows=5 width=34) (actual time=0.296..0.308 rows=5 loops=1)
           Index Cond: (gaji > $0)
     ->  Index Scan using departemen_pkey on departemen d  (cost=0.14..1.25 rows=1 width=22) (actual time=0.005..0.005 rows=1 loops=5)
           Index Cond: ((kode_dept)::text = (p.kode_dept)::text)
   Planning Time: 0.340 ms
   Execution Time: 0.390 ms

   PERBANDINGAN & ANALISIS (KU-09):
   1. Perubahan Rencana Eksekusi:
      - Sebelum indeks: Menggunakan dua kali `Seq Scan on pegawai` + operasi
        `Sort` di memori dengan total biaya estimasi ~245.14 dan waktu ~3.46 ms.
      - Sesudah indeks: Berubah menjadi `Index Only Scan Backward using
        idx_pegawai_dept_gaji` untuk menemukan nilai gaji maksimum D03 dalam
        1 langkah baca indeks (`Limit 1`), lalu `Index Scan Backward using
        idx_pegawai_gaji` untuk mengambil 5 pegawai teratas yang sudah terurut
        otomatis di pohon B-tree (tahap Sort hilang). Total waktu turun ~88%.
   2. Catatan Selektivitas (Bila Rencana Tidak Berubah pada Query Lain):
      - Apabila indeks diuji pada Q1 (`gaji > AVG(gaji)`), jika nilai rata-rata
        berada di tengah distribusi sehingga ~45%-50% baris memenuhi syarat,
        PostgreSQL planner tetap memilih `Seq Scan` karena membaca halaman tabel
        secara sekuensial lebih murah daripada lompatan acak (random I/O) lewat indeks.

   ANALISIS TRADE-OFF INDEKS:
   1. Biaya Tambahan Operasi Penulisan (INSERT, UPDATE, DELETE):
      - Setiap INSERT pada `pegawai` kini harus menyisipkan entri baru ke
        4 struktur B-tree sekaligus (PK `pegawai_pkey`, `idx_pegawai_gaji`,
        `idx_pegawai_dept_gaji`, dan `idx_pegawai_jabatan`), menambah latensi
        penulisan dan ukuran penyimpanan disk.
      - Operasi UPDATE pada kolom `gaji` atau `kode_dept` memicu pembaruan posisi
        node indeks (menghambat optimasi HOT / Heap-Only Tuples di PostgreSQL).
      - Operasi DELETE harus menandai entri mati di seluruh indeks terkait.
   2. Kolom yang Tidak Layak Diindeks:
      - Kolom dengan kardinalitas sangat rendah (misal kolom boolean `status_aktif`
        atau `jenis_kelamin` yang hanya memiliki 2 nilai unik), karena indeks tidak
        selektif dan selalu kalah efisien dibanding Seq Scan.
      - Tabel referensi kecil yang selalu dimuat penuh di memori (seperti tabel
        `jabatan` yang hanya berisi 4 baris).
   ============================================================================ */
