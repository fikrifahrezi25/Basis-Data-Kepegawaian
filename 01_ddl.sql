/* ============================================================================
   BERKAS 01_ddl.sql
   Definisi Struktur Tabel, Constraint, dan Uji Integritas Referensial (KU-01, KU-02)
   ============================================================================ */

-- 1. Pembersihan objek agar skrip bersifat idempotent (dapat dijalankan ulang - KU-01)
DROP VIEW IF EXISTS v_ringkasan_departemen CASCADE;
DROP VIEW IF EXISTS v_pegawai_publik CASCADE;
DROP TABLE IF EXISTS penugasan CASCADE;
DROP TABLE IF EXISTS pegawai CASCADE;
DROP TABLE IF EXISTS proyek CASCADE;
DROP TABLE IF EXISTS jabatan CASCADE;
DROP TABLE IF EXISTS departemen CASCADE;

-- 2. Pembuatan Tabel Induk (Master Tables)
CREATE TABLE departemen (
    kode_dept   VARCHAR(10) PRIMARY KEY,
    nama_dept   VARCHAR(100) NOT NULL,
    lokasi_dept VARCHAR(100) NOT NULL
);

CREATE TABLE jabatan (
    kode_jabatan VARCHAR(10) PRIMARY KEY,
    nama_jabatan VARCHAR(100) NOT NULL
);

CREATE TABLE proyek (
    kode_proyek VARCHAR(10) PRIMARY KEY,
    nama_proyek VARCHAR(150) NOT NULL
);

-- 3. Pembuatan Tabel Anak & Tabel Penghubung (Transactional/Bridge Tables)
CREATE TABLE pegawai (
    nip          VARCHAR(20) PRIMARY KEY,
    nama_pegawai VARCHAR(100) NOT NULL,
    gaji         NUMERIC(14, 2) NOT NULL CHECK (gaji > 0),
    kode_dept    VARCHAR(10) NOT NULL,
    kode_jabatan VARCHAR(10) NOT NULL,
    CONSTRAINT fk_pegawai_dept
        FOREIGN KEY (kode_dept) REFERENCES departemen(kode_dept)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_pegawai_jabatan
        FOREIGN KEY (kode_jabatan) REFERENCES jabatan(kode_jabatan)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE penugasan (
    nip         VARCHAR(20) NOT NULL,
    kode_proyek VARCHAR(10) NOT NULL,
    jam_kerja   INT NOT NULL CHECK (jam_kerja >= 0),
    PRIMARY KEY (nip, kode_proyek),
    CONSTRAINT fk_penugasan_pegawai
        FOREIGN KEY (nip) REFERENCES pegawai(nip)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_penugasan_proyek
        FOREIGN KEY (kode_proyek) REFERENCES proyek(kode_proyek)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- 4. Penerapan ALTER TABLE (Menambah batasan bisnis tambahan setelah tabel dibuat)
ALTER TABLE penugasan
    ADD CONSTRAINT chk_jam_kerja_maksimal CHECK (jam_kerja <= 300);

ALTER TABLE departemen
    ADD CONSTRAINT uq_nama_dept UNIQUE (nama_dept);

/* ============================================================================
   KASUS UJI KU-02: UJI PELANGGARAN FOREIGN KEY
   Pengujian dijalankan di 02_dml.sql (bagian 9), setelah data master terisi,
   agar penyebab galat hanya satu: kunci yang dirujuk tidak ada. Perintah ujinya:

   Uji 1: INSERT INTO penugasan (nip, kode_proyek, jam_kerja)
          VALUES ('P999', 'PR01', 40);
          Galat yang diharapkan: violates foreign key constraint
          "fk_penugasan_pegawai" (Key (nip)=(P999) is not present in table "pegawai")

   Uji 2: INSERT INTO pegawai (nip, nama_pegawai, gaji, kode_dept, kode_jabatan)
          VALUES ('P999', 'Anonim', 5000000, 'D99', 'J01');
          Galat yang diharapkan: violates foreign key constraint
          "fk_pegawai_dept" (Key (kode_dept)=(D99) is not present in table "departemen")

   Pesan galat yang sebenarnya muncul tercetak sebagai NOTICE dan tersimpan
   pada output/02_dml.txt setelah skrip dijalankan.
   ============================================================================ */
