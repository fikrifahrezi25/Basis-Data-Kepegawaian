-- ----------------------------------------------------------------------------
-- View 1: v_pegawai_publik
-- Kebutuhan : staf non-keuangan melihat identitas, umur, dan status kepegawaian
--             tanpa mengakses kolom sensitif gaji (prinsip least privilege).
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_pegawai_publik AS
SELECT
    nip,
    nama_pegawai,
    umur,
    status_pegawai,
    kode_dept,
    kode_jabatan
FROM pegawai;

-- ----------------------------------------------------------------------------
-- View 2: v_ringkasan_departemen
-- Kebutuhan : ringkasan jumlah pegawai, jumlah aktif (30-45), jumlah pensiun
--             (>= 60), total gaji, dan rata-rata gaji per departemen.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_ringkasan_departemen AS
SELECT
    d.kode_dept,
    d.nama_dept,
    d.lokasi_dept,
    COUNT(p.nip) AS jumlah_pegawai,
    COUNT(p.nip) FILTER (WHERE p.umur BETWEEN 30 AND 45 AND p.status_pegawai = 'Aktif') AS jumlah_aktif_30_45,
    COUNT(p.nip) FILTER (WHERE p.umur >= 60 AND p.status_pegawai = 'Pensiun') AS jumlah_pensiun,
    COALESCE(SUM(p.gaji), 0) AS total_gaji,
    ROUND(COALESCE(AVG(p.gaji), 0), 2) AS rata_rata_gaji
FROM departemen d
LEFT JOIN pegawai p ON d.kode_dept = p.kode_dept
GROUP BY d.kode_dept, d.nama_dept, d.lokasi_dept;

/* ============================================================================
   ANALISIS SIFAT UPDATABLE VIEW
   1. v_pegawai_publik -> UPDATABLE (otomatis di PostgreSQL)
      - Merujuk satu tabel dasar (pegawai) tanpa DISTINCT, GROUP BY, HAVING,
        LIMIT, OFFSET, UNION, agregat, atau window function.
      - Setiap kolom memetakan 1-ke-1 ke kolom tabel pegawai termasuk PK nip.
   2. v_ringkasan_departemen -> TIDAK UPDATABLE (read-only)
      - Menggunakan JOIN dua tabel, GROUP BY, dan fungsi agregat COUNT/SUM/AVG.
      - Nilai agregat tidak dapat dipetakan balik ke baris tunggal tabel dasar.
   ============================================================================ */

-- ============================================================================
-- KU-06: hasil v_ringkasan_departemen identik dengan query agregasi aslinya
-- ============================================================================
SELECT
    kode_dept,
    nama_dept,
    lokasi_dept,
    jumlah_pegawai,
    jumlah_aktif_30_45,
    jumlah_pensiun,
    total_gaji,
    rata_rata_gaji
FROM v_ringkasan_departemen
ORDER BY kode_dept;

(
    SELECT kode_dept, nama_dept, lokasi_dept, jumlah_pegawai, jumlah_aktif_30_45, jumlah_pensiun, total_gaji, rata_rata_gaji
    FROM v_ringkasan_departemen
    EXCEPT
    SELECT
        d.kode_dept,
        d.nama_dept,
        d.lokasi_dept,
        COUNT(p.nip),
        COUNT(p.nip) FILTER (WHERE p.umur BETWEEN 30 AND 45 AND p.status_pegawai = 'Aktif'),
        COUNT(p.nip) FILTER (WHERE p.umur >= 60 AND p.status_pegawai = 'Pensiun'),
        COALESCE(SUM(p.gaji), 0),
        ROUND(COALESCE(AVG(p.gaji), 0), 2)
    FROM departemen d
    LEFT JOIN pegawai p ON d.kode_dept = p.kode_dept
    GROUP BY d.kode_dept, d.nama_dept, d.lokasi_dept
)
UNION ALL
(
    SELECT
        d.kode_dept,
        d.nama_dept,
        d.lokasi_dept,
        COUNT(p.nip),
        COUNT(p.nip) FILTER (WHERE p.umur BETWEEN 30 AND 45 AND p.status_pegawai = 'Aktif'),
        COUNT(p.nip) FILTER (WHERE p.umur >= 60 AND p.status_pegawai = 'Pensiun'),
        COALESCE(SUM(p.gaji), 0),
        ROUND(COALESCE(AVG(p.gaji), 0), 2)
    FROM departemen d
    LEFT JOIN pegawai p ON d.kode_dept = p.kode_dept
    GROUP BY d.kode_dept, d.nama_dept, d.lokasi_dept
    EXCEPT
    SELECT kode_dept, nama_dept, lokasi_dept, jumlah_pegawai, jumlah_aktif_30_45, jumlah_pensiun, total_gaji, rata_rata_gaji
    FROM v_ringkasan_departemen
);

-- ============================================================================
-- KU-07: pembuktian empiris updatable view
-- ============================================================================
-- A. UPDATE melalui v_pegawai_publik -> BERHASIL dan tembus ke tabel pegawai
UPDATE v_pegawai_publik
SET nama_pegawai = 'Budi Santoso, M.Kom.'
WHERE nip = 'P001';

SELECT nip, nama_pegawai, umur, status_pegawai FROM pegawai WHERE nip = 'P001';

-- Kembalikan nama semula agar data konsisten
UPDATE v_pegawai_publik
SET nama_pegawai = 'Budi Santoso'
WHERE nip = 'P001';

-- B. UPDATE melalui v_ringkasan_departemen -> GAGAL
DO $$
DECLARE
    v_gagal boolean := false;
BEGIN
    BEGIN
        EXECUTE $q$UPDATE v_ringkasan_departemen
                    SET lokasi_dept = 'Semarang'
                    WHERE kode_dept = 'D01'$q$;
    EXCEPTION WHEN OTHERS THEN
        v_gagal := true;
        RAISE NOTICE 'KU-07 B DITOLAK sesuai harapan (SQLSTATE %): %', SQLSTATE, SQLERRM;
    END;
    IF NOT v_gagal THEN
        RAISE EXCEPTION 'KU-07 B GAGAL: UPDATE pada view agregat tidak ditolak';
    END IF;
END
$$;
