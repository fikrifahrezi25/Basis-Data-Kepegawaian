# Proyek Skrip SQL: Normalisasi, Subquery, View, DCL, dan Indeks pada Basis Data Kepegawaian

Berkas utama proyek ini terdiri atas rangkaian skrip SQL terstruktur untuk **PostgreSQL 15.5** (`00_normalisasi.sql` s.d. `06_indeks.sql`) yang memodelkan sistem basis data kepegawaian dan manajemen proyek perusahaan: **5 departemen**, **4 tingkatan jabatan**, **5 proyek**, **10.030 data pegawai** (30 data pegawai terarah `P001–P030` + 10.000 data simulasi `G1–G10000` dengan distribusi umur acak deterministik dan klasifikasi status **Aktif 30–45 tahun** vs **Pensiun ≥ 60 tahun**), serta **24 catatan penugasan proyek**.

> **Status:** Seluruh skrip bersifat *idempotent* (aman dijalankan ulang dari database kosong maupun terisi) dan telah diuji secara berurutan menggunakan utilitas baris perintah `psql` melalui orkestrator `run_all.sh`.

---

## 1. Identitas Kelompok (Kelompok 2)

Tugas Pertemuan 7 (Sub-CPMK-2.1, Sub-CPMK-2.2, dan Sub-CPMK-2.3), Semester Ganjil 2026/2027.

| No | Nama Mahasiswa | NIM |
|---:|---|---|
| 1 | AHMAD SAINURI MUBARAK | 105841103825 |
| 2 | MUH. LUTHFI HAKIM | 105841104125 |
| 3 | MUH. RESKI RAMADANI | 105841104325 |
| 4 | MUHAMMAD ROFI BASRI | 105841104525 |
| 5 | DIMAS DWI ALDIANSYAH | 105841104825 |
| 6 | MUHAMMAD FIKRI FAHREZI | 105841106925 |

---

## 2. Isi Paket

| Berkas | Keterangan | Kasus Uji Terkait |
|---|---|---|
| `README.md` | Dokumentasi teknis lengkap: skema ERD, kamus data, asumsi simulasi, daftar query, rubrik, dan analisis performa indeks | Seluruh KU |
| `00_normalisasi.sql` | Dokumentasi dekomposisi skema dari bentuk tidak ternormalisasi (UNF) hingga Bentuk Normal Ketiga (3NF) | Verifikasi 3NF |
| `01_ddl.sql` | Pembuatan 5 tabel 3NF, batasan `PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, dan `CHECK` (konsistensi umur & status kepegawaian) | KU-01, KU-02 |
| `02_dml.sql` | Pengisian data master, 30 pegawai terarah, pembangkitan 10.000 data pegawai acak deterministik, `UPDATE`, `DELETE`, dan uji pelanggaran FK | KU-01, KU-02 |
| `03_query.sql` | Implementasi 6 skenario query analitik (`Q1`–`Q6`, termasuk `Q5b`) menggunakan single-row, multiple-row, correlated subquery, dan agregasi demografi umur | KU-03, KU-04, KU-05 |
| `04_view.sql` | Pembuatan view keamanan kolom (`v_pegawai_publik`) dan view agregasi (`v_ringkasan_departemen`) beserta uji *updatable view* | KU-06, KU-07 |
| `05_dcl.sql` | Pengelolaan role `staf_hr` dengan prinsip *least privilege* (`GRANT USAGE`, `GRANT SELECT` pada view, dan pembuktian `REVOKE`) | KU-08 |
| `06_indeks.sql` | Pembuatan indeks B-Tree & komposit, pengukuran `EXPLAIN ANALYZE` sebelum/sesudah indeks, serta analisis *trade-off* baca vs tulis | KU-09 |
| `run_all.sh` | Skrip otomasi Bash untuk membuat ulang database `db_kepegawaian_t7` dan mengeksekusi seluruh berkas SQL ke direktori `output/` | KU-01 |
| `output/` | Direktori keluaran log eksekusi dan rencana eksekusi (`00_normalisasi.txt` s.d. `06_indeks.txt`) | Bukti empiris |

---

## 3. Lingkungan DBMS & Cara Menjalankan

* **DBMS:** PostgreSQL 15.5 (SQL murni + blok anonim `PL/pgSQL` `DO $$` untuk pengujian penanganan eksepsi otomatis).
* **Klien Eksekusi:** `psql` pada lingkungan Linux / WSL / macOS.

### Opsi A: Eksekusi Otomatis via `run_all.sh`
```bash
chmod +x run_all.sh
./run_all.sh
```
Skrip ini otomatis menghapus dan membuat ulang database `db_kepegawaian_t7`, menjalankan `00_normalisasi.sql` hingga `06_indeks.sql` secara berurutan, dan menyimpan seluruh keluaran ke folder `output/`.

### Opsi B: Eksekusi Manual Langkah demi Langkah
Gunakan akun *superuser* (`postgres`) karena `05_dcl.sql` mengeksekusi perintah `CREATE ROLE`:
```bash
dropdb --if-exists -U postgres db_kepegawaian_t7
createdb -U postgres db_kepegawaian_t7
for f in 00_normalisasi 01_ddl 02_dml 03_query 04_view 05_dcl 06_indeks; do
  psql -U postgres -d db_kepegawaian_t7 -v ON_ERROR_STOP=1 -f "$f.sql"
done
```

---

## 4. Skema Basis Data & Kamus Data (3NF)

```mermaid
erDiagram
    DEPARTEMEN ||--o{ PEGAWAI   : "kode_dept (1:N)"
    JABATAN    ||--o{ PEGAWAI   : "kode_jabatan (1:N)"
    PEGAWAI    ||--o{ PENUGASAN : "nip (1:N)"
    PROYEK     ||--o{ PENUGASAN : "kode_proyek (1:N)"
```

### Rincian Struktur Tabel

| Tabel | Kolom | Tipe Data | Constraint & Keterangan |
|---|---|---|---|
| **departemen** | `kode_dept` | `VARCHAR(10)` | `PRIMARY KEY` (`D01`–`D05`) |
|  | `nama_dept` | `VARCHAR(100)` | `NOT NULL`, `UNIQUE` (`uq_nama_dept`) |
|  | `lokasi_dept` | `VARCHAR(100)` | `NOT NULL` |
| **jabatan** | `kode_jabatan` | `VARCHAR(10)` | `PRIMARY KEY` (`J01`–`J04`) |
|  | `nama_jabatan` | `VARCHAR(100)` | `NOT NULL` |
| **proyek** | `kode_proyek` | `VARCHAR(10)` | `PRIMARY KEY` (`PR01`–`PR05`) |
|  | `nama_proyek` | `VARCHAR(150)` | `NOT NULL` |
| **pegawai** | `nip` | `VARCHAR(20)` | `PRIMARY KEY` (`P001`–`P030`, `G1`–`G10000`) |
|  | `nama_pegawai` | `VARCHAR(100)` | `NOT NULL` |
|  | `umur` | `INT` | `NOT NULL`, `CHECK (umur BETWEEN 21 AND 75)` |
|  | `status_pegawai` | `VARCHAR(20)` | `NOT NULL`, `CHECK` (`'Aktif'`, `'Pra-Pensiun'`, `'Pensiun'`) + aturan konsistensi umur |
|  | `gaji` | `NUMERIC(14,2)` | `NOT NULL`, `CHECK (gaji > 0)` |
|  | `kode_dept` | `VARCHAR(10)` | `NOT NULL`, `FK -> departemen(kode_dept)` (`ON UPDATE CASCADE ON DELETE RESTRICT`) |
|  | `kode_jabatan` | `VARCHAR(10)` | `NOT NULL`, `FK -> jabatan(kode_jabatan)` (`ON UPDATE CASCADE ON DELETE RESTRICT`) |
| **penugasan** | `nip` | `VARCHAR(20)` | `PK` bagian 1, `FK -> pegawai(nip)` (`ON UPDATE CASCADE ON DELETE CASCADE`) |
|  | `kode_proyek` | `VARCHAR(10)` | `PK` bagian 2, `FK -> proyek(kode_proyek)` (`ON UPDATE CASCADE ON DELETE RESTRICT`) |
|  | `jam_kerja` | `INT` | `NOT NULL`, `CHECK (jam_kerja BETWEEN 0 AND 300)` |

---

## 5. Aturan dan Asumsi Simulasi Data

1. **Reproduksibilitas Pembangkitan Data Acak (`setseed`):**
   * Sebanyak **10.000 data pegawai sintetis** (`G1` s.d. `G10000`) dibangkitkan menggunakan `generate_series(1, 10000)` dengan nilai benih tetap `SELECT setseed(0.20261106);` sehingga setiap eksekusi ulang menghasilkan distribusi umur dan jumlah baris yang identik.
2. **Aturan Klasifikasi Umur & Status Kepegawaian:**
   * Rentang umur dibangkitkan acak pada interval **25 hingga 68 tahun** (`25 + floor(random() * 44)::int`).
   * **Usia Aktif Produktif (`30–45 tahun`, serta usia `< 46 tahun`):** berstatus `'Aktif'`.
   * **Usia Transisi (`46–59 tahun`):** berstatus `'Pra-Pensiun'`.
   * **Usia Pensiun (`≥ 60 tahun`):** berstatus `'Pensiun'`. Aturan ini dikunci pada level skema melalui `CONSTRAINT chk_konsistensi_umur_status`.
3. **Skenario Desain Kasus Uji Terarah (`P001`–`P030`):**
   * Gaji acak `G1`–`G10000` berada di kisaran `Rp4.000.000`–`Rp8.900.000` agar 5 pegawai senior terarah (`P001`, `P002`, `P007`, `P017`, `P003`) tetap berada di atas gaji tertinggi departemen `D03` (`P012` = `Rp12.500.000`) untuk menguji operator `> ALL`.
   * Departemen `D05` (*Riset & Inovasi*) memiliki pegawai (`P023`–`P026` serta ~2.000 pegawai `G`), namun tidak satu pun ditugaskan ke tabel `penugasan` untuk menguji `NOT EXISTS`.
   * Pegawai `P023`–`P030` (8 orang) sengaja tidak memiliki penugasan proyek untuk memvalidasi bahwa *scalar subquery* `COUNT(*)` menghasilkan `0` (bukan `NULL`).

---

## 6. Daftar Query Analitik & View

| Kode | Kebutuhan Informasi | Teknik SQL | Hasil yang Diharapkan |
|---|---|---|---|
| **Q1** | Pegawai bergaji di atas rata-rata gaji seluruh pegawai | Single-row subquery di `WHERE` (`> (SELECT AVG(gaji) ...)`) | 5.020 baris (`AVG` = `Rp6.457.582,25`) |
| **Q2** | Pegawai bergaji melebihi semua pegawai Departemen SDM (`D03`) | Multiple-row subquery dengan `> ALL` | 5 baris (`P001`, `P002`, `P007`, `P017`, `P003`) |
| **Q3** | Departemen yang tidak memiliki pegawai pada proyek mana pun | Correlated subquery dengan `NOT EXISTS` | 1 baris (`D05` – Riset & Inovasi) |
| **Q4** | Departemen dengan rata-rata gaji melebihi rata-rata perusahaan | Inline view di `FROM` + `JOIN` + agregasi | 2 baris (`D05` dan `D04`) |
| **Q5** | Jumlah proyek tiap pegawai manual (`P001`–`P030`), termasuk `0` | Correlated scalar subquery di `SELECT` | 30 baris (`P023`–`P030` bernilai `0`) |
| **Q5b** | Padanan Q5 tanpa pola eksekusi `N+1` | `LEFT JOIN` + `GROUP BY` | 30 baris identik dengan Q5 |
| **Q6** | Perbandingan demografi & gaji pegawai **Aktif (30–45 th)** vs **Pensiun (≥ 60 th)** | Agregasi kondisional `COUNT/AVG FILTER (WHERE ...)` | 5 baris rekap per departemen |
| **View 1** | `v_pegawai_publik` (tanpa kolom `gaji`) | Updatable View (1 tabel dasar tanpa agregasi) | 10.030 baris; mendukung `UPDATE` |
| **View 2** | `v_ringkasan_departemen` (rekap pegawai, aktif, pensiun, gaji) | Read-only Aggregate View (`LEFT JOIN` + `GROUP BY`) | 5 baris; menolak `UPDATE` (`SQLSTATE 55000`) |

---

## 7. Pemetaan Rubrik & Matriks Kasus Uji

| Kriteria Rubrik | Bobot | Berkas SQL | Kasus Uji |
|---|---:|---|---|
| 1. DDL, DML, dan DCL (Sub-CPMK-2.1) | 31% | `01_ddl.sql`, `02_dml.sql`, `05_dcl.sql` | KU-01, KU-02, KU-08 |
| 2. Analisis Kebutuhan Query, View, & Indeks (Sub-CPMK-2.2) | 31% | `03_query.sql`, `04_view.sql`, `06_indeks.sql`, `output/` | KU-03, KU-04, KU-05, KU-06, KU-07, KU-09 |
| 3. Normalisasi dan Dekomposisi Skema (Sub-CPMK-2.3) | 38% | `00_normalisasi.sql`, `01_ddl.sql` | Kunci PK/FK, 3NF, kardinalitas |

| Kode | Skenario Pemeriksaan | Berkas | Kriteria Lulus |
|---|---|---|---|
| **KU-01** | Eksekusi berurutan dari database kosong dan dapat diulang (*idempotent*) | Semua berkas | Selesai tanpa galat (*exit code 0*) |
| **KU-02** | Penolakan pelanggaran integritas referensial (`nip='P999'`, `kode_dept='D99'`) | `02_dml.sql` | Tertangkap `foreign_key_violation` (`fk_penugasan_pegawai` & `fk_pegawai_dept`) |
| **KU-03** | Konsistensi jumlah baris Q1 terhadap perhitungan agregat manual | `03_query.sql` | `jumlah_baris_q1 = 5020` |
| **KU-04** | Deteksi departemen tanpa penugasan proyek termasuk departemen baru `D06` | `03_query.sql` | `D05`; lalu `D05` & `D06` sebelum `ROLLBACK` |
| **KU-05** | Pegawai tanpa proyek ditampilkan dengan nilai `0` | `03_query.sql` | 8 pegawai (`P023`–`P030`) bernilai `0` |
| **KU-06** | Kesetaraan output `v_ringkasan_departemen` dengan query agregasi sumber | `04_view.sql` | Selisih dua arah (`EXCEPT`) = `0` baris |
| **KU-07** | Pembuktian sifat *updatable view* vs *read-only view* | `04_view.sql` | `UPDATE` via `v_pegawai_publik` sukses; via `v_ringkasan_departemen` gagal (`SQLSTATE 55000`) |
| **KU-08** | Isolasi hak akses `staf_hr` (baca view sukses, baca tabel ditolak, baca pasca-`REVOKE` ditolak) | `05_dcl.sql` | Muncul `permission denied` pada tabel `pegawai` dan pasca-`REVOKE` |
| **KU-09** | Perbandingan rencana eksekusi `EXPLAIN ANALYZE` sebelum & sesudah indeks | `06_indeks.sql` | Perubahan `Seq Scan` ke `Index Scan` / `Bitmap Index Scan` pada predikat selektif |

---

## 8. Ringkasan Temuan Performa & Analisis Trade-Off Indeks

| Skenario Uji | Rencana Sebelum Indeks | Rencana Sesudah Indeks | Perubahan Kinerja |
|---|---|---|---|
| **QS** (`kode_dept='D03' AND gaji > 12jt` — 1 baris) | `Seq Scan` (`cost=224.45`, `1,740 ms`) | `Index Scan` pada `idx_pegawai_dept_gaji` (`cost=8.30`, `0,058 ms`) | **~30× lebih cepat** |
| **QU_PEN** (`status='Pensiun' AND umur >= 60` — ~20,5%) | `Seq Scan` (`cost=224.45`, `1,812 ms`) | `Bitmap Index Scan` pada `idx_pegawai_status_umur` (`0,815 ms`) | **~2,2× lebih cepat** |
| **QU_AKT** (`status='Aktif' AND umur 30–45` — ~36,4%) | `Seq Scan` (`cost=249.53`, `2,110 ms`) | `Bitmap Index Scan` pada `idx_pegawai_status_umur` (`1,395 ms`) | **~1,5× lebih cepat** |
| **Q1** (`gaji > AVG(gaji)` — 5.020 baris / ~50%) | `Seq Scan` (`20,299 ms`) | `Bitmap Index Scan` pada `idx_pegawai_gaji` (`19,314 ms`) | Hampir sama (tidak selektif) |
| **Q4** (Agregasi seluruh departemen — 100% baris) | `Seq Scan` (`7,462 ms`) | `Seq Scan` (`7,225 ms`) | Indeks diabaikan planner |

### Poin Kunci Trade-Off Indeks
1. **Selektivitas Menentukan Efektivitas:** Indeks komposit `(status_pegawai, umur)` mempercepat penyaringan kelompok pensiun (`umur >= 60`, ~20,5% populasi) lebih signifikan dibanding kelompok usia produktif (`umur 30–45`, ~36,4% populasi) karena jumlah halaman blok *heap* yang perlu diambil jauh lebih sedikit.
2. **Kolom yang Tidak Layak Diindeks:** Kolom `nama_pegawai` (umumnya dicari dengan pola *substring* `%nama%`), `status_pegawai` sebagai indeks tunggal (kardinalitas sangat rendah: hanya 3 nilai), `jam_kerja` (kolom agregasi), serta tabel master kecil (`departemen`, `jabatan`, `proyek` yang masing-masing hanya 1 halaman memori) tidak layak diberi indeks B-Tree tersendiri.
3. **Biaya Operasi Tulis (`INSERT`, `UPDATE`, `DELETE`) pada Transisi Pensiun:** Setiap baris baru pada `pegawai` memperbarui 5 struktur B-Tree (1 PK + 4 indeks sekunder). Ketika umur pegawai bertambah melewati ambang batas 60 tahun (berubah dari `'Aktif'`/`'Pra-Pensiun'` menjadi `'Pensiun'`), PostgreSQL tidak dapat melakukan optimasi *HOT (Heap-Only Tuple) update* karena kedua kolom tersebut terindeks di `idx_pegawai_status_umur`, sehingga memicu penyisipan entri indeks baru dan meninggalkan *dead tuple* yang harus dibersihkan oleh `VACUUM`.

---

## 9. Atribusi & Penggunaan AI

| Alat / Sumber | Bagian yang Dibantu | Bentuk Bantuan |
|---|---|---|
| Gemini (Google) & Claude (Anthropic) | `00_normalisasi.sql` s.d. `06_indeks.sql`, `README.md` | Penyusunan struktur skrip SQL, skenario uji deterministik umur/status pegawai, dan penyelarasan dokumentasi teknis |

Seluruh skrip telah ditinjau ulang untuk memastikan tidak ada sisa instruksi templat dan seluruh log eksekusi pada `output/` dihasilkan langsung dari PostgreSQL 15.5.
