-- 0. Kosongkan tabel agar berkas bersifat idempotent (KU-01)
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

-- 4. Data 30 Pegawai Manual (P001 - P030) dengan variasi umur, status, & gaji
INSERT INTO pegawai (nip, nama_pegawai, umur, status_pegawai, gaji, kode_dept, kode_jabatan) VALUES
    ('P001', 'Budi Santoso',      42, 'Aktif',       18500000, 'D01', 'J04'),
    ('P002', 'Rina Wijaya',       38, 'Aktif',       16000000, 'D01', 'J03'),
    ('P003', 'Dimas Pratama',     34, 'Aktif',       13500000, 'D01', 'J02'),
    ('P004', 'Siti Rahmawati',    31, 'Aktif',       12000000, 'D01', 'J02'),
    ('P005', 'Andi Saputra',      28, 'Aktif',        9500000, 'D01', 'J01'),
    ('P006', 'Maya Kusuma',       26, 'Aktif',        8800000, 'D01', 'J01'),
    ('P007', 'Hendra Gunawan',    61, 'Pensiun',     15000000, 'D02', 'J04'),
    ('P008', 'Lestari Putri',     44, 'Aktif',       11500000, 'D02', 'J03'),
    ('P009', 'Fajar Nugroho',     36, 'Aktif',        8500000, 'D02', 'J02'),
    ('P010', 'Nadia Permata',     29, 'Aktif',        7200000, 'D02', 'J01'),
    ('P011', 'Rizky Ramadhan',    27, 'Aktif',        6800000, 'D02', 'J01'),
    ('P012', 'Dewi Anggraini',    62, 'Pensiun',     12500000, 'D03', 'J04'),
    ('P013', 'Eko Prasetyo',      45, 'Aktif',        9000000, 'D03', 'J03'),
    ('P014', 'Fitri Handayani',   33, 'Aktif',        6500000, 'D03', 'J02'),
    ('P015', 'Galih Setiawan',    30, 'Aktif',        5200000, 'D03', 'J01'),
    ('P016', 'Intan Maharani',    25, 'Aktif',        4800000, 'D03', 'J01'),
    ('P017', 'Joko Susilo',       60, 'Pensiun',     14000000, 'D04', 'J04'),
    ('P018', 'Kartika Sari',      52, 'Pra-Pensiun', 10200000, 'D04', 'J03'),
    ('P019', 'Lukman Hakim',      39, 'Aktif',        7800000, 'D04', 'J02'),
    ('P020', 'Mega Utami',        32, 'Aktif',        6100000, 'D04', 'J01'),
    ('P021', 'Nanda Kurniawan',   29, 'Aktif',        5500000, 'D04', 'J01'),
    ('P022', 'Oki Firmansyah',    27, 'Aktif',        5300000, 'D04', 'J01'),
    ('P023', 'Putri Amelia',      41, 'Aktif',        9800000, 'D05', 'J03'),
    ('P024', 'Qori Maulana',      35, 'Aktif',        7400000, 'D05', 'J02'),
    ('P025', 'Reza Pahlevi',      30, 'Aktif',        5900000, 'D05', 'J01'),
    ('P026', 'Salsa Nabila',      26, 'Aktif',        5100000, 'D05', 'J01'),
    ('P027', 'Taufik Hidayat',    48, 'Pra-Pensiun',  8200000, 'D01', 'J02'),
    ('P028', 'Umi Kalsum',        64, 'Pensiun',      6400000, 'D02', 'J01'),
    ('P029', 'Vina Panduwinata',  55, 'Pra-Pensiun',  5700000, 'D03', 'J01'),
    ('P030', 'Wahyu Hidayat',     63, 'Pensiun',      5000000, 'D04', 'J01');

-- 5. Data Penugasan Proyek (24 baris; D05 & P023-P030 sengaja kosong untuk KU-04 & KU-05)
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

-- 6. Pembangkitan 10.000 Data Pegawai Uji Indeks (G1 - G10000) dengan Umur Acak
-- Seed tetap digunakan agar pembangkitan umur acak bersifat deterministik
-- Rentang umur: 25 s.d. 68 tahun (44 variasi)
-- Klasifikasi status:
--   * umur >= 60          -> 'Pensiun'
--   * umur 46 s.d. 59     -> 'Pra-Pensiun'
--   * umur <= 45 (30..45) -> 'Aktif'
SELECT setseed(0.20261106);

INSERT INTO pegawai (nip, nama_pegawai, umur, status_pegawai, gaji, kode_dept, kode_jabatan)
SELECT
    'G' || g,
    'Pegawai ' || g,
    umur_acak,
    CASE
        WHEN umur_acak >= 60 THEN 'Pensiun'
        WHEN umur_acak >= 46 THEN 'Pra-Pensiun'
        ELSE 'Aktif'
    END,
    4000000 + (g % 50) * 100000,
    'D0' || ((g % 5) + 1),
    'J0' || ((g % 4) + 1)
FROM (
    SELECT g, 25 + floor(random() * 44)::int AS umur_acak
    FROM generate_series(1, 10000) AS g
) sub;

-- 7. Operasi DML: UPDATE
-- Penyesuaian gaji sebesar 10% untuk Budi Santoso (P001) -> 20.350.000
UPDATE pegawai
SET gaji = gaji * 1.10
WHERE nip = 'P001';

-- 8. Operasi DML: DELETE
INSERT INTO penugasan (nip, kode_proyek, jam_kerja)
VALUES ('P022', 'PR03', 15);

DELETE FROM penugasan
WHERE nip = 'P022' AND kode_proyek = 'PR03';

-- 9. KASUS UJI KU-02: pelanggaran FOREIGN KEY harus ditolak
DO $$
BEGIN
    EXECUTE $q$INSERT INTO penugasan (nip, kode_proyek, jam_kerja)
                VALUES ('P999', 'PR01', 40)$q$;
    RAISE EXCEPTION 'KU-02 Uji 1 GAGAL: INSERT tidak ditolak';
EXCEPTION WHEN foreign_key_violation THEN
    RAISE NOTICE 'KU-02 Uji 1 DITOLAK sesuai harapan: %', SQLERRM;
END
$$;

DO $$
BEGIN
    EXECUTE $q$INSERT INTO pegawai (nip, nama_pegawai, umur, status_pegawai, gaji, kode_dept, kode_jabatan)
                VALUES ('P999', 'Anonim', 35, 'Aktif', 5000000, 'D99', 'J01')$q$;
    RAISE EXCEPTION 'KU-02 Uji 2 GAGAL: INSERT tidak ditolak';
EXCEPTION WHEN foreign_key_violation THEN
    RAISE NOTICE 'KU-02 Uji 2 DITOLAK sesuai harapan: %', SQLERRM;
END
$$;
