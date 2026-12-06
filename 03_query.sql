/* ============================================================================
   BERKAS 03_query.sql
   Implementasi dan Analisis Query Subquery (Sub-CPMK-2.2)
   Mencakup kasus uji KU-03, KU-04, dan KU-05.
   ============================================================================ */

-- ============================================================================
-- Q1
-- Kebutuhan  : Menampilkan daftar pegawai yang memiliki gaji di atas rata-rata
--              gaji seluruh pegawai di perusahaan, diurutkan dari gaji tertinggi.
-- Dekomposisi: Langkah 1: Subquery menghitung satu nilai agregat AVG(gaji) dari
--              seluruh tabel pegawai.
--              Langkah 2: Query utama memfilter baris pegawai yang kolom gajinya
--              lebih besar dari nilai skalar hasil Langkah 1.
-- Teknik     : Single-row subquery pada klausa WHERE dengan operator '>'.
--              Aman menggunakan '>' karena fungsi agregat AVG() tanpa GROUP BY
--              dijamin selalu mengembalikan tepat 1 baris (skalar). Jika subquery
--              mengembalikan >1 baris, PostgreSQL akan memunculkan error:
--              "more than one row returned by a subquery used as an expression".
-- Performa   : Subquery independen dievaluasi hanya 1 kali oleh optimizer, lalu
--              hasilnya disimpan sebagai konstanta pembanding. Pembuatan indeks
--              pada kolom `gaji` dapat membantu apabila selektivitas filter tinggi.
-- Hasil yang diharapkan: Menampilkan pegawai dengan gaji > rata-rata (~6.458.599).
-- ============================================================================
SELECT
    nip,
    nama_pegawai,
    gaji
FROM pegawai
WHERE gaji > (
    SELECT AVG(gaji)
    FROM pegawai
)
ORDER BY gaji DESC, nip ASC;

-- Verifikasi Manual KU-03: Memastikan jumlah baris Q1 identik dengan perhitungan manual
SELECT
    ROUND(AVG(gaji), 2) AS rata_rata_gaji,
    COUNT(*) FILTER (WHERE gaji > (SELECT AVG(gaji) FROM pegawai)) AS jumlah_baris_q1
FROM pegawai;


-- ============================================================================
-- Q2
-- Kebutuhan  : Menemukan pegawai yang gajinya melampaui seluruh pegawai di
--              Departemen Sumber Daya Manusia ('D03').
-- Dekomposisi: Langkah 1: Subquery mengambil seluruh daftar gaji pegawai pada
--              kode_dept = 'D03'.
--              Langkah 2: Query utama membandingkan gaji tiap pegawai terhadap
--              seluruh nilai himpunan hasil Langkah 1 menggunakan '> ALL'.
-- Teknik     : Multiple-row subquery pada klausa WHERE dengan operator '> ALL'.
--              Perbedaan '> ALL' vs '> ANY': '> ALL' mewajibkan gaji lebih besar
--              dari nilai MAKSIMUM himpunan (strict), sedangkan '> ANY' cukup lebih
--              besar dari nilai MINIMUM himpunan. Jika subquery mengembalikan
--              himpunan kosong (0 baris), '> ALL' bernilai TRUE secara vacuous
--              (seluruh pegawai lolos), sedangkan '> ANY' bernilai FALSE.
-- Performa   : Subquery independen dieksekusi 1 kali. Indeks komposit pada
--              (kode_dept, gaji) sangat optimal karena langsung mengambil nilai
--              maksimum gaji D03 dari ujung indeks tanpa membaca seluruh tabel.
-- Hasil yang diharapkan: Pegawai dengan gaji > 12.500.000 (gaji tertinggi di D03),
--              yaitu P001 (20.350.000), P002 (16.000.000), P007 (15.000.000),
--              P017 (14.000.000), dan P003 (13.500.000) -> total 5 baris.
-- ============================================================================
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


-- ============================================================================
-- Q3
-- Kebutuhan  : Mengidentifikasi departemen yang sama sekali tidak memiliki
--              pegawai yang sedang ditugaskan pada proyek mana pun.
-- Dekomposisi: Langkah 1: Untuk setiap kandidat baris departemen `d`, cek
--              keberadaan pegawai di departemen tersebut yang tercatat di tabel
--              `penugasan`.
--              Langkah 2: Kembalikan baris departemen jika tidak ada satu pun
--              kecocokan ditemukan (NOT EXISTS).
-- Teknik     : Correlated subquery pada klausa WHERE dengan operator NOT EXISTS.
--              Dipilih NOT EXISTS dibanding NOT IN karena NOT EXISTS bekerja
--              berdasarkan logika boolean dua nilai (TRUE/FALSE) dan kebal
--              terhadap jebakan nilai NULL (jika subquery NOT IN mengandung satu
--              saja nilai NULL, seluruh hasil query menjadi kosong/unknown).
-- Performa   : Secara konseptual dievaluasi per baris departemen (hanya 5-6 baris),
--              dan PostgreSQL mengoptimalkannya menjadi Hash Anti Join / Nested
--              Loop Anti Join. Indeks pada pegawai(kode_dept) mempercepat pencarian.
-- Hasil yang diharapkan: D05 (Riset & Inovasi) muncul karena tidak ada pegawainya
--              yang memiliki penugasan proyek (KU-04).
-- ============================================================================
SELECT
    d.kode_dept,
    d.nama_dept,
    d.lokasi_dept
FROM departemen d
WHERE NOT EXISTS (
    SELECT 1
    FROM pegawai p
    JOIN penugasan pn ON p.nip = pn.nip
    WHERE p.kode_dept = d.kode_dept
)
ORDER BY d.kode_dept;

-- Verifikasi KU-04: Menambahkan departemen baru tanpa pegawai ('D06'),
-- menjalankan ulang Q3 untuk membuktikan 'D06' otomatis terdeteksi, lalu
-- membersihkan kembali agar data awal tetap konsisten.
BEGIN;
INSERT INTO departemen (kode_dept, nama_dept, lokasi_dept)
VALUES ('D06', 'Hukum & Kepatuhan', 'Medan');

SELECT
    d.kode_dept,
    d.nama_dept,
    d.lokasi_dept
FROM departemen d
WHERE NOT EXISTS (
    SELECT 1
    FROM pegawai p
    JOIN penugasan pn ON p.nip = pn.nip
    WHERE p.kode_dept = d.kode_dept
)
ORDER BY d.kode_dept;
ROLLBACK;


-- ============================================================================
-- Q4
-- Kebutuhan  : Menampilkan departemen yang rata-rata gajinya melebihi rata-rata
--              gaji keseluruhan perusahaan, lengkap dengan jumlah pegawai dan
--              total anggaran gajinya.
-- Dekomposisi: Langkah 1: Subquery pada klausa FROM (inline view) menghitung
--              agregasi jumlah pegawai, total gaji, dan rata-rata gaji per kode_dept.
--              Langkah 2: Query utama melakukan JOIN hasil agregasi dengan tabel
--              departemen dan memfilter baris yang rata_gaji_dept > AVG perusahaan.
-- Teknik     : Subquery di klausa FROM (derived table / inline view) yang dipadukan
--              dengan JOIN dan agregasi. Jauh lebih jelas, modular, dan mudah
--              dirawat dibanding menjalankan dua query terpisah secara manual
--              karena agregasi per departemen dilakukan dalam satu alur deklaratif.
-- Performa   : Subquery agregasi dievaluasi sekali menggunakan HashAggregate,
--              kemudian di-join ke tabel departemen yang berukuran kecil.
-- Hasil yang diharapkan: Departemen dengan rata-rata gaji > ~6.458.599.
-- ============================================================================
SELECT
    d.kode_dept,
    d.nama_dept,
    agregat.jumlah_pegawai,
    agregat.total_gaji,
    ROUND(agregat.rata_gaji, 2) AS rata_gaji_dept
FROM departemen d
JOIN (
    SELECT
        kode_dept,
        COUNT(nip) AS jumlah_pegawai,
        SUM(gaji) AS total_gaji,
        AVG(gaji) AS rata_gaji
    FROM pegawai
    GROUP BY kode_dept
) agregat ON d.kode_dept = agregat.kode_dept
WHERE agregat.rata_gaji > (
    SELECT AVG(gaji)
    FROM pegawai
)
ORDER BY agregat.rata_gaji DESC;


-- ============================================================================
-- Q5
-- Kebutuhan  : Menampilkan daftar pegawai manual beserta jumlah proyek yang
--              sedang diikutinya (termasuk angka 0 bagi yang tidak berproyek).
-- Dekomposisi: Langkah 1: Query utama membaca identitas pegawai dari tabel pegawai.
--              Langkah 2: Untuk setiap baris pegawai, scalar subquery di klausa
--              SELECT menghitung COUNT(kode_proyek) pada tabel penugasan.
-- Teknik     : Correlated scalar subquery pada klausa SELECT. Karena menggunakan
--              fungsi agregat COUNT(*), subquery selalu mengembalikan nilai 0
--              (bukan NULL) ketika pegawai tidak ditemukan di tabel penugasan (KU-05).
-- Performa   : Konsekuensi utama subquery berkorelasi di klausa SELECT adalah
--              potensi evaluasi ulang untuk setiap baris yang dihasilkan query luar
--              (pola N+1 jika tidak dioptimalkan planner). Untuk dataset besar,
--              LEFT JOIN dengan GROUP BY umumnya lebih efisien, namun indeks PK
--              komposit (nip, kode_proyek) pada `penugasan` menjaga lookup tetap cepat.
-- Hasil yang diharapkan: Pegawai P027-P030 tampil dengan jumlah_proyek = 0 (KU-05).
-- ============================================================================
SELECT
    p.nip,
    p.nama_pegawai,
    (
        SELECT COUNT(*)
        FROM penugasan pn
        WHERE pn.nip = p.nip
    ) AS jumlah_proyek
FROM pegawai p
WHERE p.nip LIKE 'P%'
ORDER BY jumlah_proyek DESC, p.nip ASC;
