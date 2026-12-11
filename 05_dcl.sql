-- 1. Bersihkan hak dan role lama agar skrip dapat dijalankan ulang (idempotent)
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'staf_hr') THEN
        REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM staf_hr;
        REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM staf_hr;
        REVOKE USAGE ON SCHEMA public FROM staf_hr;
    END IF;
END
$$;

DROP ROLE IF EXISTS staf_hr;

-- 2. Buat role staf_hr
CREATE ROLE staf_hr LOGIN PASSWORD 'PasswordHR2026!';

-- 3. Hak minimal: USAGE pada schema dan SELECT hanya pada view publik
GRANT USAGE ON SCHEMA public TO staf_hr;
GRANT SELECT ON v_pegawai_publik TO staf_hr;

-- ============================================================================
-- KU-08: simulasi akses sebagai staf_hr
-- ============================================================================
-- Uji 1: baca v_pegawai_publik -> BERHASIL (2 baris, tanpa kolom gaji)
SET ROLE staf_hr;
SELECT nip, nama_pegawai, umur, status_pegawai, kode_dept, kode_jabatan
FROM v_pegawai_publik
WHERE nip IN ('P001', 'P002');
RESET ROLE;

-- Uji 2: baca tabel pegawai (memuat gaji) langsung -> DITOLAK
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
