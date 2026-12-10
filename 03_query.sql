/* ============================================================================
   BERKAS 03_query.sql
   Implementasi dan Analisis Query Subquery (Sub-CPMK-2.2)
   Mencakup kasus uji KU-03, KU-04, dan KU-05.
   Catatan: baris penanda "-- Qn" dan "-- KU-nn" dipakai run_all.sh untuk
   memisahkan hasil ke output/Qn.txt. Jangan mengubah bentuk baris penanda itu.
   ============================================================================ */

-- ============================================================================
-- Q1
-- Kebutuhan  : Daftar pegawai bergaji di atas rata-rata gaji seluruh pegawai,
--              diurutkan dari gaji tertinggi.
-- Dekomposisi: Langkah 1: subquery menghitung satu nilai AVG(gaji) dari seluruh
--              tabel pegawai.
--              Langkah 2: query utama menyaring pegawai yang gajinya lebih besar
--              dari nilai skalar hasil langkah 1.
-- Teknik     : Single-row subquery di klausa WHERE dengan operator '>'.
--              Aman memakai '>' karena AVG() tanpa GROUP BY selalu mengembalikan
--              tepat 1 baris. Bila subquery mengembalikan >1 baris, PostgreSQL
--              menolak dengan galat "more than one row returned by a subquery
--              used as an expression".
--              Alternatif: menghitung AVG di query terpisah lalu menulis
--              angkanya manual; ditolak karena nilainya statis dan basi begitu
--              data berubah.
-- Performa   : Subquery independen (tidak berkorelasi), dievaluasi 1 kali lalu
--              hasilnya dipakai sebagai konstanta. Sekitar separuh baris lolos
--              filter, sehingga indeks pada gaji kecil manfaatnya; planner
--              umumnya tetap memilih Seq Scan (lihat 06_indeks.sql).
-- Hasil yang diharapkan: rata-rata gaji 6.457.582,25; 5.020 baris. Lima baris
--              teratas: P001 (20.350.000), P002, P007, P017, P003.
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

-- ============================================================================
-- KU-03
-- Verifikasi manual: jumlah baris Q1 harus sama dengan hitungan terpisah
-- pegawai bergaji > AVG(gaji). Hasil yang diharapkan: rata_rata_gaji =
-- 6457582.25 dan jumlah_baris_q1 = 5020.
-- ============================================================================
SELECT
    ROUND(AVG(gaji), 2) AS rata_rata_gaji,
    COUNT(*) FILTER (WHERE gaji > (SELECT AVG(gaji) FROM pegawai)) AS jumlah_baris_q1
FROM pegawai;


-- ============================================================================
-- Q2
-- Kebutuhan  : Pegawai yang gajinya melampaui seluruh pegawai di Departemen
--              Sumber Daya Manusia ('D03').
-- Dekomposisi: Langkah 1: subquery mengambil semua gaji pegawai kode_dept='D03'.
--              Langkah 2: query utama membandingkan gaji tiap pegawai terhadap
--              seluruh nilai himpunan itu dengan '> ALL'.
-- Teknik     : Multiple-row subquery di WHERE dengan '> ALL'.
--              '> ALL' mewajibkan gaji lebih besar dari nilai MAKSIMUM himpunan
--              (ketat: yang bergaji sama tidak lolos, jadi P012 sendiri tidak
--              muncul). '> ANY' cukup lebih besar dari nilai MINIMUM himpunan
--              dan akan meloloskan hampir semua pegawai. Bila himpunan kosong,
--              '> ALL' bernilai TRUE (semua pegawai lolos), sedangkan '> ANY'
--              bernilai FALSE.
--              Alternatif: p.gaji > (SELECT MAX(gaji) ...). Hasilnya sama bila
--              D03 punya pegawai; pada himpunan kosong MAX bernilai NULL
--              sehingga tidak ada baris lolos (perilaku berbeda).
-- Performa   : Subquery independen. PostgreSQL umumnya mengeksekusi '> ALL
--              (subquery)' sebagai SubPlan dan tidak otomatis mengubahnya menjadi
--              MAX. Bentuk MAX dapat dilayani Index Only Scan pada indeks
--              komposit (kode_dept, gaji). Kolom yang layak diindeks:
--              pegawai(kode_dept, gaji). Perbandingan rencana ada di
--              06_indeks.sql.
-- Hasil yang diharapkan: 5 baris (gaji > 12.500.000): P001 (20.350.000),
--              P002 (16.000.000), P007 (15.000.000), P017 (14.000.000),
--              P003 (13.500.000).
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
-- Kebutuhan  : Departemen yang tidak punya satu pun pegawai yang ditugaskan
--              pada proyek mana pun.
-- Dekomposisi: Langkah 1: untuk tiap baris departemen d, subquery mencari
--              pegawai departemen itu yang tercatat di penugasan.
--              Langkah 2: departemen lolos bila tidak ada kecocokan sama sekali.
-- Teknik     : Correlated subquery dengan NOT EXISTS. Dipilih dibanding NOT IN
--              karena NOT EXISTS memakai logika dua nilai dan kebal terhadap
--              NULL: satu nilai NULL di hasil subquery NOT IN membuat seluruh
--              hasil menjadi kosong (unknown). Dibanding LEFT JOIN ... IS NULL,
--              NOT EXISTS lebih langsung menyatakan maksud "tidak ada".
-- Performa   : Secara konsep dievaluasi per baris departemen (hanya 5-6 baris);
--              planner lazimnya mengubahnya menjadi anti join. Indeks pada
--              pegawai(kode_dept) dan PK penugasan(nip, kode_proyek) membantu.
-- Hasil yang diharapkan: 1 baris, D05 Riset & Inovasi (Yogyakarta), karena
--              P023-P026 tidak punya penugasan (KU-04).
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

-- ============================================================================
-- KU-04
-- Verifikasi: tambahkan departemen baru D06 tanpa pegawai, jalankan ulang Q3,
-- lalu ROLLBACK agar data awal tidak berubah. Hasil yang diharapkan di dalam
-- transaksi: 2 baris (D05 dan D06). Setelah ROLLBACK, D06 hilang.
-- ============================================================================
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
-- Kebutuhan  : Departemen yang rata-rata gajinya melebihi rata-rata gaji
--              perusahaan, lengkap dengan jumlah pegawai dan total gaji.
-- Dekomposisi: Langkah 1: subquery di FROM (inline view) menghitung COUNT, SUM,
--              dan AVG gaji per kode_dept.
--              Langkah 2: query utama men-JOIN hasilnya ke departemen dan
--              menyaring rata-rata departemen > AVG(gaji) perusahaan (subquery
--              skalar di WHERE).
-- Teknik     : Subquery di FROM + JOIN + agregasi, dipadukan dengan single-row
--              subquery. Lebih jelas dan mudah dirawat daripada beberapa query
--              terpisah yang hasilnya dibandingkan manual, karena seluruh
--              logika berada dalam satu pernyataan deklaratif. Alternatif:
--              GROUP BY ... HAVING AVG(gaji) > (SELECT AVG(gaji) ...) lebih
--              ringkas; inline view dipilih agar agregat per departemen bisa
--              dipakai ulang sebagai kolom keluaran.
-- Performa   : Agregasi per departemen dihitung 1 kali (HashAggregate) pada
--              10.030 baris, lalu di-JOIN ke tabel departemen yang kecil. AVG
--              perusahaan dihitung 1 kali. Indeks tidak banyak membantu karena
--              seluruh baris pegawai harus dibaca untuk diagregasi.
-- Hasil yang diharapkan: 2 baris. D05 (2.004 pegawai, rata-rata 6.650.798,40)
--              lalu D04 (2.007 pegawai, rata-rata 6.554.010,96). Rata-rata
--              perusahaan 6.457.582,25.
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
-- Kebutuhan  : Nama pegawai manual beserta jumlah proyek yang diikutinya,
--              termasuk angka 0 bagi yang tidak berproyek.
-- Dekomposisi: Langkah 1: query utama membaca pegawai ber-NIP awalan 'P'.
--              Langkah 2: untuk tiap pegawai, scalar subquery di SELECT
--              menghitung baris penugasan miliknya.
-- Teknik     : Correlated scalar subquery di klausa SELECT. COUNT(*) selalu
--              mengembalikan 0 (bukan NULL) bila tidak ada baris cocok, sehingga
--              pegawai tanpa proyek tampil 0 (KU-05). Alternatif: LEFT JOIN +
--              GROUP BY (lihat Q5b) memberi hasil sama.
-- Performa   : Subquery berkorelasi berpotensi dievaluasi per baris pegawai
--              (pola N+1) bila planner tidak mengoptimalkannya. Di sini hanya 30
--              baris (filter 'P%') dan pencarian per nip dilayani PK komposit
--              (nip, kode_proyek). Untuk data besar, LEFT JOIN + GROUP BY lebih
--              aman.
-- Hasil yang diharapkan: 30 baris. P001 dan P003 = 2 proyek; P002 dan
--              P004-P022 = 1 proyek; P023-P030 (8 pegawai) = 0.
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

-- ============================================================================
-- Q5b
-- Padanan Q5 tanpa pola N+1 (LEFT JOIN + GROUP BY). Hasil yang diharapkan
-- identik dengan Q5: 30 baris, P023-P030 bernilai 0.
-- ============================================================================
SELECT
    p.nip,
    p.nama_pegawai,
    COUNT(pn.kode_proyek) AS jumlah_proyek
FROM pegawai p
LEFT JOIN penugasan pn ON pn.nip = p.nip
WHERE p.nip LIKE 'P%'
GROUP BY p.nip, p.nama_pegawai
ORDER BY jumlah_proyek DESC, p.nip ASC;
