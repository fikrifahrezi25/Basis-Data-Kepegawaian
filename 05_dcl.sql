/* ============================================================================
   BERKAS 05_dcl.sql
   Penerapan Kontrol Akses (DCL) dengan Prinsip Least Privilege (Sub-CPMK-2.1)
   Mencakup kasus uji KU-08.
   ============================================================================ */

-- 1. Bersihkan hak akses & role lama agar skrip dapat dijalankan ulang (idempotent)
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
CREATE ROLE staf_hr LOGIN PASSWORD 'PasswordHR2026!';

-- 3. Berikan izin akses minimal (USAGE pada schema & SELECT hanya pada view publik)
GRANT USAGE ON SCHEMA public TO staf_hr;
GRANT SELECT ON v_pegawai_publik TO staf_hr;

-- ============================================================================
-- KASUS UJI KU-08: Simulasi Akses Menggunakan SET ROLE staf_hr
-- ============================================================================
SET ROLE staf_hr;

-- Uji 1: Membaca v_pegawai_publik -> BERHASIL
SELECT nip, nama_pegawai, kode_dept, kode_jabatan
FROM v_pegawai_publik
WHERE nip IN ('P001', 'P002');

/* Uji 2: Membaca langsung tabel induk `pegawai` (memuat gaji) -> DITOLAK
   Perintah uji:
   SELECT nip, nama_pegawai, gaji FROM pegawai LIMIT 3;

   Pesan Galat PostgreSQL:
   ERROR:  permission denied for table pegawai
*/

-- Kembalikan sesi ke superuser/pemilik objek sebelum mencabut hak akses
RESET ROLE;

-- 4. Penerapan REVOKE untuk mencabut hak akses baca pada view
REVOKE SELECT ON v_pegawai_publik FROM staf_hr;

/* Uji 3: Setelah REVOKE, membaca v_pegawai_publik -> DITOLAK
   Perintah uji setelah SET ROLE staf_hr:
   SELECT * FROM v_pegawai_publik LIMIT 3;

   Pesan Galat PostgreSQL:
   ERROR:  permission denied for view v_pegawai_publik
*/

-- Berikan kembali hak akses SELECT pada v_pegawai_publik sebagai kondisi akhir proyek
GRANT SELECT ON v_pegawai_publik TO staf_hr;
