# Proyek Skrip SQL: Subquery, View, dan Indeks pada Basis Data Kepegawaian

Tugas Pertemuan 7 (Sub-CPMK-2.2), Semester Ganjil 2026/2027.

## 1. Identitas (Kelompok 2)

| No | Nama | NIM |
|---:|---|---|
| 1 | AHMAD SAINURI MUBARAK | 105841103825 |
| 2 | MUH. LUTHFI HAKIM | 105841104125 |
| 3 | MUH. RESKI RAMADANI | 105841104325 |
| 4 | MUHAMMAD ROFI BASRI | 105841104525 |
| 5 | DIMAS DWI ALDIANSYAH | 105841104825 |
| 6 | MUHAMMAD FIKRI FAHREZI | 105841106925 |

## 2. DBMS dan versi

PostgreSQL, versi: 15.5. Hanya SQL murni, dijalankan lewat `psql`.

## 3. Cara menjalankan

Isi paket: `README.md`, `00_normalisasi.sql` s.d. `06_indeks.sql`, `run_all.sh`, dan folder `output/` (dibuat oleh `run_all.sh`).

```bash
PGUSER=postgres DB=db_kepegawaian ./run_all.sh
```

Atau manual pada database kosong, berurutan, dengan akun superuser (`05_dcl.sql` memakai `CREATE ROLE`):

```bash
createdb -U postgres db_kepegawaian
for f in 00_normalisasi 01_ddl 02_dml 03_query 04_view 05_dcl 06_indeks; do
  psql -U postgres -d db_kepegawaian -v ON_ERROR_STOP=1 -f "$f.sql"
done
```

Semua skrip idempotent (`DROP ... IF EXISTS`, `TRUNCATE`, pembersihan role dan indeks), sehingga dapat dijalankan ulang. `run_all.sh` menyimpan hasil di `output/`: `Q1.txt` s.d. `Q5b.txt`, `KU-03.txt`, `KU-04.txt` (hasil panjang dipotong menjadi 20 baris pertama ditambah jumlah baris), serta `00_normalisasi.txt`, `01_ddl.txt`, `02_dml.txt` (memuat hasil uji KU-02), `04_view.txt` (KU-06, KU-07), `05_dcl.txt` (KU-08), dan `06_indeks.txt` (rencana eksekusi KU-09).

## 4. Daftar query

| Query | Kebutuhan informasi | Teknik | Hasil yang diharapkan |
|---|---|---|---|
| Q1 | Pegawai bergaji di atas rata-rata seluruh pegawai | Single-row subquery di `WHERE` | 5.020 baris |
| Q2 | Pegawai yang gajinya melebihi semua gaji pegawai D03 | Multiple-row subquery `> ALL` | 5 baris (P001, P002, P007, P017, P003) |
| Q3 | Departemen tanpa pegawai yang ditugaskan di proyek mana pun | Correlated subquery `NOT EXISTS` | 1 baris (D05) |
| Q4 | Departemen dengan rata-rata gaji di atas rata-rata perusahaan | Subquery di `FROM` + agregasi + `JOIN` | 2 baris (D05, D04) |
| Q5 | Jumlah proyek tiap pegawai manual, termasuk 0 | Scalar subquery di `SELECT` | 30 baris (P023-P030 bernilai 0) |

Tambahan: Q5b (padanan Q5 dengan `LEFT JOIN`), view `v_pegawai_publik` (tanpa `gaji`, updatable) dan `v_ringkasan_departemen` (agregasi, read-only), serta role `staf_hr` (hanya `SELECT` pada `v_pegawai_publik`).

## 5. Pemetaan berkas dan kasus uji terhadap rubrik

| Kriteria rubrik | Bobot | Berkas | Kasus uji |
|---|---:|---|---|
| 1. DDL, DML, DCL (Sub-CPMK-2.1) | 31% | `01_ddl.sql`, `02_dml.sql`, `05_dcl.sql` | KU-01, KU-02, KU-08 |
| 2. Analisis Kebutuhan Query (Sub-CPMK-2.2) | 31% | `03_query.sql`, `04_view.sql`, `06_indeks.sql`, `output/` | KU-03, KU-04, KU-05, KU-06, KU-07, KU-09 |
| 3. Normalisasi dan Dekomposisi (Sub-CPMK-2.3) | 38% | `00_normalisasi.sql`, `01_ddl.sql` | kunci, relasi, kardinalitas |

| Kode | Pemeriksaan | Berkas | Hasil yang diharapkan |
|---|---|---|---|
| KU-01 | Berjalan berurutan dari database kosong dan dapat diulang | semua | Tanpa galat |
| KU-02 | Pelanggaran FK ditolak (NIP `P999`, departemen `D99`) | `02_dml.sql` | Galat `fk_penugasan_pegawai` dan `fk_pegawai_dept` |
| KU-03 | Jumlah baris Q1 sama dengan hitungan manual | `03_query.sql` | `jumlah_baris_q1` = 5020 |
| KU-04 | Q3 mendeteksi departemen tanpa penugasan, termasuk yang baru | `03_query.sql` | D05; D05 dan D06 dalam transaksi uji |
| KU-05 | Q5 menampilkan 0 untuk pegawai tanpa proyek | `03_query.sql` | P023-P030 = 0 |
| KU-06 | View ringkasan identik dengan query agregasi asli | `04_view.sql` | Selisih = 0 baris |
| KU-07 | `UPDATE` via view publik berhasil, via view agregat gagal | `04_view.sql` | Galat "cannot update view" |
| KU-08 | `staf_hr` baca view berhasil, baca tabel ditolak, baca view setelah `REVOKE` ditolak | `05_dcl.sql` | `permission denied` |
| KU-09 | Rencana eksekusi sebelum dan sesudah indeks | `06_indeks.sql` | Akses indeks pada predikat selektif |

Angka "hasil yang diharapkan" dihitung dari data `02_dml.sql`. Cocokkan dengan isi `output/` setelah skrip dijalankan.

## 6. Ringkasan temuan performa indeks

| Query | Sebelum indeks | Sesudah indeks |
|---|---|---|
| Selektif (1 baris) | Seq Scan, 1,740 ms | Index Scan `idx_pegawai_dept_gaji`, 0,058 ms |
| Q1 (5.020 baris) | Seq Scan, 20,299 ms | Bitmap Index Scan `idx_pegawai_gaji`, 19,314 ms |
| Q4 | Seq Scan, 7,462 ms | Seq Scan, 7,225 ms |
| Q2 (`> ALL`) | Seq Scan + SubPlan, 833,477 ms | Index Scan Backward + SubPlan, 1.972,971 ms |

Indeks paling berdampak pada query yang selektif: pada `kode_dept = 'D03' AND gaji > 12000000` (1 baris), rencana berubah dari `Seq Scan` (biaya 224,45; 1,740 ms) menjadi `Index Scan` pada `idx_pegawai_dept_gaji` (biaya 8,30; 0,058 ms), sekitar 30 kali lebih cepat. Pada query yang tidak selektif, indeks nyaris tidak membantu: Q1 (5.020 dari 10.030 baris lolos) beralih ke `Bitmap Index Scan`, tetapi waktunya hampir sama (20,299 ms menjadi 19,314 ms), dan Q4 tetap `Seq Scan` (7,462 ms menjadi 7,225 ms), karena pengurutan dan agregasi tetap memproses seluruh baris. Q2 dengan `> ALL` justru melambat (833,477 ms menjadi 1.972,971 ms pada satu kali ukur), karena subquery tetap berupa SubPlan yang dievaluasi untuk setiap baris pegawai sehingga indeks hanya mengubah cara membaca tabel, bukan jumlah evaluasi. Dengan kata lain, manfaat indeks ditentukan oleh selektivitas predikat dan bentuk query, bukan sekadar ada atau tidaknya indeks. Harganya adalah biaya tulis, sebab setiap `INSERT` pada `pegawai` kini memperbarui empat B-Tree.

## 7. Atribusi & Penggunaan AI

*(Isi sesuai kenyataan. Pernyataan ini harus konsisten dengan pilihan pada formulir pengumpulan LMS.)*

| Alat / sumber | Bagian yang dibantu | Bentuk bantuan |
|---|---|---|
| Claude (Anthropic) | `README.md`, `run_all.sh`, draf `00_normalisasi.sql`, perbaikan komentar pada `02`-`06` | Menyusun draf dan merapikan dokumentasi serta komentar sesuai ketentuan LMS; kelompok meninjau dan menyesuaikan |
| *[isi alat/sumber lain, mis. dokumentasi PostgreSQL]* | *[isi berkas/bagian]* | *[isi, mis. memahami pesan galat atau sintaks `generate_series`]* |

Analisis normalisasi dan komentar analisis query harus dipahami dan dapat dijelaskan secara lisan oleh setiap anggota. Ubah kalimat atau tabel ini bila tidak sesuai dengan yang sebenarnya.

Seluruh data (nama, gaji, penugasan) bersifat fiktif untuk keperluan pembelajaran.
