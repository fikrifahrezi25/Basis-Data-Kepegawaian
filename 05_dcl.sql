/* ============================================================================
   BERKAS 05_dcl.sql
   Kontrol Akses (DCL) dengan Prinsip Least Privilege (Sub-CPMK-2.1)
   Mencakup kasus uji KU-08. Jalankan sebagai superuser/pemilik database.
   ============================================================================ */

-- 1. Bersihkan hak dan role lama agar skrip dapat dijalankan ulang (idempotent)
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'staf_hr') THEN
        REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM staf_hr;
        REVOKE USAGE ON SCHEMA public FROM staf_hr;
    END IF;
END
$$;

DROP ROLE IF EXISTS staf_hr;

-- 2. Buat role staf_hr
-- Catatan: password tertulis di skrip hanya untuk keperluan pembelajaran.
CREATE ROLE staf_hr LOGIN PASSWORD 'PasswordHR2026!';

-- 3. Hak minimal: USAGE pada schema dan SELECT hanya pada view publik
GRANT USAGE ON SCHEMA public TO staf_hr;
GRANT SELECT ON v_pegawai_publik TO staf_hr;

-- ============================================================================
-- KU-08: simulasi akses sebagai staf_hr
-- ============================================================================
-- Uji 1: baca v_pegawai_publik -> BERHASIL (harapan: 2 baris)
SET ROLE staf_hr;
SELECT nip, nama_pegawai, kode_dept, kode_jabatan
FROM v_pegawai_publik
WHERE nip IN ('P001', 'P002');
RESET ROLE;

-- Uji 2: baca tabel pegawai (memuat gaji) langsung -> DITOLAK
-- Dibungkus blok DO agar galat tercetak sebagai NOTICE dan skrip berlanjut.
-- SET LOCAL ROLE hanya berlaku di dalam blok ini.
-- Galat yang diharapkan: permission denied for table pegawai
DO $$
BEGIN
    SET LOCAL ROLE staf_hr;
    PERFORM nip, nama_pegawai, gaji FROM pegawai LIMIT 3;
    RAISE EXCEPTION 'KU-08 Uji 2 GAGAL: staf_hr berhasil membaca tabel pegawai';
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'KU-08 Uji 2 DITOLAK sesuai harapan: %', SQLERRM;
END
$$;

-- 4. REVOKE: cabut hak baca pada view
REVOKE SELECT ON v_pegawai_publik FROM staf_hr;

-- Uji 3: setelah REVOKE, baca v_pegawai_publik -> DITOLAK
-- Galat yang diharapkan: permission denied for view v_pegawai_publik
DO $$
BEGIN
    SET LOCAL ROLE staf_hr;
    PERFORM nip FROM v_pegawai_publik LIMIT 3;
    RAISE EXCEPTION 'KU-08 Uji 3 GAGAL: staf_hr masih bisa membaca view setelah REVOKE';
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'KU-08 Uji 3 DITOLAK sesuai harapan: %', SQLERRM;
END
$$;

-- Kondisi akhir proyek: kembalikan hak SELECT pada view publik
GRANT SELECT ON v_pegawai_publik TO staf_hr;
