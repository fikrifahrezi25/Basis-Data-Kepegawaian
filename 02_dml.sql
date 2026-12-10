/* ============================================================================
   BERKAS 02_dml.sql
   Pengisian Data Manual Terarah, Pembangkitan 10.000 Data Uji Indeks,
   serta Operasi UPDATE dan DELETE
   ============================================================================ */

-- 0. Kosongkan tabel agar berkas ini dapat dijalankan ulang tanpa menjalankan 01_ddl.sql (KU-01)
TRUNCATE TABLE penugasan, pegawai, proyek, jabatan, departemen CASCADE;

-- 1. Data Master Departemen (D01-D05)
-- Catatan Desain Uji: D05 (Riset & Inovasi) sengaja tidak memiliki pegawai yang
-- ditugaskan pada proyek mana pun untuk menguji Q3 (KU-04).
INSERT INTO departemen (kode_dept, nama_dept, lokasi_dept) VALUES
    ('D01', 'Teknologi Informasi', 'Jakarta'),
    ('D02', 'Keuangan & Akuntansi', 'Jakarta'),
    ('D03', 'Sumber Daya Manusia', 'Bandung'),
    ('D04', 'Pemasaran & Penjualan', 'Surabaya'),
    ('D05', 'Riset & Inovasi', 'Yogyakarta');

-- 2. Data Master Jabatan (J01-J04)
INSERT INTO jabatan (kode_jabatan, nama_jabatan) VALUES
    ('J01', 'Staf Junior'),
    ('J02', 'Analis Senior'),
    ('J03', 'Kepala Bagian'),
    ('J04', 'Manajer');

-- 3. Data Master Proyek (PR01-PR05)
INSERT INTO proyek (kode_proyek, nama_proyek) VALUES
    ('PR01', 'Modernisasi ERP Core'),
    ('PR02', 'Audit Kepatuhan Sistem'),
    ('PR03', 'Portal Layanan Karyawan'),
    ('PR04', 'Analitik Prediktif Pasar'),
    ('PR05', 'Sistem Keamanan Zero-Trust');

-- 4. Data 30 Pegawai Manual (P001 - P030) dengan variasi gaji antardepartemen
-- Desain uji Q2 (> ALL): gaji tertinggi D03 adalah 12.500.000 (P012); lima pegawai
-- dari D01, D02, dan D04 bergaji lebih tinggi sehingga Q2 menghasilkan 5 baris.
INSERT INTO pegawai (nip, nama_pegawai, gaji, kode_dept, kode_jabatan) VALUES
    ('P001', 'Budi Santoso',      18500000, 'D01', 'J04'),
    ('P002', 'Rina Wijaya',       16000000, 'D01', 'J03'),
    ('P003', 'Dimas Pratama',     13500000, 'D01', 'J02'),
    ('P004', 'Siti Rahmawati',    12000000, 'D01', 'J02'),
    ('P005', 'Andi Saputra',       9500000, 'D01', 'J01'),
    ('P006', 'Maya Kusuma',        8800000, 'D01', 'J01'),
    ('P007', 'Hendra Gunawan',    15000000, 'D02', 'J04'),
    ('P008', 'Lestari Putri',     11500000, 'D02', 'J03'),
    ('P009', 'Fajar Nugroho',      8500000, 'D02', 'J02'),
    ('P010', 'Nadia Permata',      7200000, 'D02', 'J01'),
    ('P011', 'Rizky Ramadhan',     6800000, 'D02', 'J01'),
    ('P012', 'Dewi Anggraini',    12500000, 'D03', 'J04'),
    ('P013', 'Eko Prasetyo',       9000000, 'D03', 'J03'),
    ('P014', 'Fitri Handayani',    6500000, 'D03', 'J02'),
    ('P015', 'Galih Setiawan',     5200000, 'D03', 'J01'),
    ('P016', 'Intan Maharani',     4800000, 'D03', 'J01'),
    ('P017', 'Joko Susilo',       14000000, 'D04', 'J04'),
    ('P018', 'Kartika Sari',      10200000, 'D04', 'J03'),
    ('P019', 'Lukman Hakim',       7800000, 'D04', 'J02'),
    ('P020', 'Mega Utami',         6100000, 'D04', 'J01'),
    ('P021', 'Nanda Kurniawan',    5500000, 'D04', 'J01'),
    ('P022', 'Oki Firmansyah',     5300000, 'D04', 'J01'),
    ('P023', 'Putri Amelia',       9800000, 'D05', 'J03'),
    ('P024', 'Qori Maulana',       7400000, 'D05', 'J02'),
    ('P025', 'Reza Pahlevi',       5900000, 'D05', 'J01'),
    ('P026', 'Salsa Nabila',       5100000, 'D05', 'J01'),
    ('P027', 'Taufik Hidayat',     8200000, 'D01', 'J02'),
    ('P028', 'Umi Kalsum',         6400000, 'D02', 'J01'),
    ('P029', 'Vina Panduwinata',   5700000, 'D03', 'J01'),
    ('P030', 'Wahyu Hidayat',      5000000, 'D04', 'J01');

-- 5. Data Penugasan Proyek
-- Catatan Desain Uji:
-- * Pegawai dari D05 (P023-P026) sengaja TIDAK dimasukkan ke penugasan (uji KU-04).
-- * Pegawai P027-P030 juga TIDAK memiliki proyek. Bersama P023-P026 (seluruh D05),
--   maka delapan pegawai (P023-P030) bernilai 0 pada Q5 (uji KU-05).
INSERT INTO penugasan (nip, kode_proyek, jam_kerja) VALUES
    ('P001', 'PR01', 120),
    ('P001', 'PR05', 80),
    ('P002', 'PR01', 140),
    ('P003', 'PR01', 160),
    ('P003', 'PR04', 60),
    ('P004', 'PR05', 150),
    ('P005', 'PR01', 100),
    ('P006', 'PR03', 90),
    ('P007', 'PR02', 110),
    ('P008', 'PR02', 130),
    ('P009', 'PR01', 95),
    ('P010', 'PR02', 85),
    ('P011', 'PR02', 75),
    ('P012', 'PR03', 100),
    ('P013', 'PR03', 120),
    ('P014', 'PR03', 110),
    ('P015', 'PR03', 70),
    ('P016', 'PR03', 65),
    ('P017', 'PR04', 115),
    ('P018', 'PR04', 135),
    ('P019', 'PR04', 125),
    ('P020', 'PR04', 90),
    ('P021', 'PR04', 80),
    ('P022', 'PR04', 85);

-- 6. Pembangkitan 10.000 Data Pegawai Uji Indeks (G1 - G10000)
-- Rentang gaji dibangkitkan antara 4.000.000 s.d. 8.900.000 sehingga pegawai
-- senior manual (P001, P002, P007, P017, dll.) tetap menonjol di atas rata-rata.
INSERT INTO pegawai (nip, nama_pegawai, gaji, kode_dept, kode_jabatan)
SELECT
    'G' || g,
    'Pegawai ' || g,
    4000000 + (g % 50) * 100000,
    'D0' || ((g % 5) + 1),
    'J0' || ((g % 4) + 1)
FROM generate_series(1, 10000) AS g;

-- 7. Operasi DML: UPDATE
-- Tujuan: Penyesuaian gaji sebesar 10% untuk Budi Santoso (P001) karena
-- menangani dua proyek kritis sekaligus (PR01 dan PR05).
-- Dampak: Gaji P001 berubah dari 18.500.000 menjadi 20.350.000.
UPDATE pegawai
SET gaji = gaji * 1.10
WHERE nip = 'P001';

-- 8. Operasi DML: DELETE
-- Tujuan: menunjukkan DELETE dengan klausa WHERE pada kunci komposit. Sebuah baris
-- penugasan uji sementara (P022 pada PR03, 15 jam) disisipkan lebih dulu, lalu
-- dihapus. Penugasan asli P022 pada PR04 tidak tersentuh.
INSERT INTO penugasan (nip, kode_proyek, jam_kerja)
VALUES ('P022', 'PR03', 15);

-- Dampak: tepat 1 baris (P022-PR03) terhapus; master pegawai dan proyek tidak
-- terpengaruh. Jumlah penugasan akhir tetap 24.
DELETE FROM penugasan
WHERE nip = 'P022' AND kode_proyek = 'PR03';

-- 9. KASUS UJI KU-02: pelanggaran FOREIGN KEY harus ditolak
-- Tiap uji dibungkus blok DO agar galat yang diharapkan tercetak sebagai NOTICE
-- dan skrip tetap berlanjut. Bila INSERT justru berhasil, skrip dihentikan.
-- Uji 1: penugasan dengan nip yang tidak ada
DO $$
BEGIN
    EXECUTE $q$INSERT INTO penugasan (nip, kode_proyek, jam_kerja)
                VALUES ('P999', 'PR01', 40)$q$;
    RAISE EXCEPTION 'KU-02 Uji 1 GAGAL: INSERT tidak ditolak';
EXCEPTION WHEN foreign_key_violation THEN
    RAISE NOTICE 'KU-02 Uji 1 DITOLAK sesuai harapan: %', SQLERRM;
END
$$;

-- Uji 2: pegawai dengan kode_dept yang tidak ada
DO $$
BEGIN
    EXECUTE $q$INSERT INTO pegawai (nip, nama_pegawai, gaji, kode_dept, kode_jabatan)
                VALUES ('P999', 'Anonim', 5000000, 'D99', 'J01')$q$;
    RAISE EXCEPTION 'KU-02 Uji 2 GAGAL: INSERT tidak ditolak';
EXCEPTION WHEN foreign_key_violation THEN
    RAISE NOTICE 'KU-02 Uji 2 DITOLAK sesuai harapan: %', SQLERRM;
END
$$;
