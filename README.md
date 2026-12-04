# Basis Data Kepegawaian (PostgreSQL): DDL, DML, Subquery, View, DCL, dan Indeks

Proyek ini berisi tujuh berkas SQL untuk **PostgreSQL** yang membangun basis data kepegawaian perusahaan: 5 departemen, 4 jabatan, 5 proyek, **10.030 pegawai** (30 data manual terarah + 10.000 data uji yang dibangkitkan otomatis), dan 24 penugasan proyek. Skrip mencakup perancangan skema dan constraint, pengisian serta perubahan data (DML), lima query *subquery*, dua *view*, kontrol akses berbasis *least privilege* (DCL), dan analisis indeks dengan `EXPLAIN ANALYZE`.

> **Status:** seluruh angka pada README ini dihitung ulang dari data di `02_dml.sql` (bagian 5). Skrip belum dijalankan langsung pada PostgreSQL saat README ini disusun, dan hasil `EXPLAIN ANALYZE` pada bagian 6.7 adalah catatan yang tertulis di `06_index.sql`, bukan hasil yang dijalankan ulang (bagian 5.7 dan 9).

Setiap kasus uji diberi kode **KU-01 s.d. KU-09** (bagian 6.8) agar mudah ditelusuri antara skrip, hasil, dan laporan.

## 1. Isi paket

| Berkas | Ukuran | Statement | Keterangan |
|---|---:|---:|---|
| `00_normalisasi.sql` | 84 byte | 1 | Penanda verifikasi analisis normalisasi (hanya mencetak status) |
| `01_ddl.sql` | 3.554 byte | 14 | Drop objek lama, `CREATE TABLE`, `ALTER TABLE`, dan dokumentasi uji FK (KU-01, KU-02) |
| `02_dml.sql` | 5.425 byte | 9 | Data manual, pembangkitan 10.000 pegawai uji, `UPDATE`, `DELETE` |
| `03_query.sql` | 9.230 byte | 10 | Q1-Q5 (subquery) dan verifikasi KU-03, KU-04, KU-05 |
| `04_view.sql` | 4.250 byte | 7 | Dua view dan analisis *updatable view* (KU-06, KU-07) |
| `05_dcl.sql` | 2.073 byte | 10 | Role `staf_hr`, `GRANT`, `REVOKE`, `SET ROLE` (KU-08) |
| `06_index.sql` | 6.947 byte | 11 | Indeks B-Tree, indeks komposit, `EXPLAIN ANALYZE` (KU-09) |

Jumlah statement dihitung dengan memisahkan di tanda titik koma di luar komentar; blok `DO $$ ... $$` pada `05_dcl.sql` dihitung satu statement.

## 2. Cara menjalankan

**Prasyarat:** PostgreSQL (catatan hasil uji pada berkas indeks memakai versi 16) dan akun **superuser** atau pemilik database, karena `05_dcl.sql` memakai `CREATE ROLE`, `SET ROLE`, dan `RESET ROLE`.

1. Buat database kosong:

   ```bash
   createdb -U postgres db_kepegawaian
   ```

2. Jalankan berkas **berurutan** (00 sampai 06). Berkas berikutnya bergantung pada objek dari berkas sebelumnya: `03_query.sql` butuh data dari `02_dml.sql`, dan `05_dcl.sql` butuh view dari `04_view.sql`.

   ```bash
   for f in 00_normalisasi.sql 01_ddl.sql 02_dml.sql 03_query.sql 04_view.sql 05_dcl.sql 06_index.sql; do
     psql -U postgres -d db_kepegawaian -v ON_ERROR_STOP=1 -f "$f"
   done
   ```

3. Verifikasi jumlah baris dengan query pada bagian 5.1.

Di pgAdmin atau DBeaver, buka tiap berkas lalu jalankan sebagai *script* (bukan satu statement), dengan urutan yang sama.

Skrip dirancang agar dapat dijalankan berulang (KU-01): `01_ddl.sql` menghapus dua view dan lima tabel (bila ada) dengan `DROP ... IF EXISTS ... CASCADE` sebelum membuatnya ulang; `05_dcl.sql` mencabut hak, menghapus role `staf_hr` bila ada, lalu membuatnya lagi; `06_index.sql` menghapus tiga indeks buatannya sebelum membuat ulang. Untuk mengulang dari awal, jalankan lagi dari `01_ddl.sql`. Role bersifat global di tingkat klaster, sehingga tidak ikut terhapus bila database dihapus; itulah alasan `05_dcl.sql` membersihkan role lamanya sendiri.

## 3. Skema basis data

```mermaid
erDiagram
    DEPARTEMEN ||--o{ PEGAWAI    : kode_dept
    JABATAN    ||--o{ PEGAWAI    : kode_jabatan
    PEGAWAI    ||--o{ PENUGASAN  : nip
    PROYEK     ||--o{ PENUGASAN  : kode_proyek
```

| Tabel | Kolom | Tipe | Keterangan |
|---|---|---|---|
| **departemen** | kode_dept | VARCHAR(10) | PK |
|  | nama_dept | VARCHAR(100) | NOT NULL, UNIQUE (`uq_nama_dept`, ditambahkan lewat `ALTER TABLE`) |
|  | lokasi_dept | VARCHAR(100) | NOT NULL |
| **jabatan** | kode_jabatan | VARCHAR(10) | PK |
|  | nama_jabatan | VARCHAR(100) | NOT NULL |
| **proyek** | kode_proyek | VARCHAR(10) | PK |
|  | nama_proyek | VARCHAR(150) | NOT NULL |
| **pegawai** | nip | VARCHAR(20) | PK |
|  | nama_pegawai | VARCHAR(100) | NOT NULL |
|  | gaji | NUMERIC(14,2) | NOT NULL, CHECK (gaji > 0) |
|  | kode_dept | VARCHAR(10) | NOT NULL, FK -> departemen(kode_dept) (`fk_pegawai_dept`) |
|  | kode_jabatan | VARCHAR(10) | NOT NULL, FK -> jabatan(kode_jabatan) (`fk_pegawai_jabatan`) |
| **penugasan** | nip | VARCHAR(20) | PK bagian 1, FK -> pegawai(nip) (`fk_penugasan_pegawai`) |
|  | kode_proyek | VARCHAR(10) | PK bagian 2, FK -> proyek(kode_proyek) (`fk_penugasan_proyek`) |
|  | jam_kerja | INT | NOT NULL, CHECK (jam_kerja >= 0), CHECK (jam_kerja <= 300) (`chk_jam_kerja_maksimal`, lewat `ALTER TABLE`) |

`penugasan` adalah tabel penghubung relasi banyak-ke-banyak antara pegawai dan proyek; kunci utamanya komposit `(nip, kode_proyek)` sehingga satu pegawai tidak bisa tercatat dua kali pada proyek yang sama.

Aksi referensial pada foreign key:

| Foreign key | ON UPDATE | ON DELETE | Dampak |
|---|---|---|---|
| `fk_pegawai_dept` | CASCADE | RESTRICT | Departemen tidak bisa dihapus selama masih punya pegawai; perubahan kode ikut merambat |
| `fk_pegawai_jabatan` | CASCADE | RESTRICT | Jabatan tidak bisa dihapus selama masih disandang pegawai |
| `fk_penugasan_pegawai` | CASCADE | CASCADE | Menghapus pegawai ikut menghapus riwayat penugasannya |
| `fk_penugasan_proyek` | CASCADE | RESTRICT | Proyek tidak bisa dihapus selama masih punya penugasan |

Normalisasi (`00_normalisasi.sql` hanya mencetak status, sehingga analisisnya dirangkum di sini dari skema):

| Bentuk normal | Pemenuhan dalam skema |
|---|---|
| 1NF | Semua kolom bernilai atomik; tidak ada kolom berulang. Setiap tabel punya kunci utama |
| 2NF | Pada `penugasan` (kunci komposit), satu-satunya atribut non-kunci `jam_kerja` bergantung pada seluruh kunci `(nip, kode_proyek)`, bukan sebagian |
| 3NF | Nama departemen, lokasi, nama jabatan, dan nama proyek dipisah ke tabel master sehingga tidak ada ketergantungan transitif di `pegawai` atau `penugasan` |

Daftar master data:

| Kode | Departemen | Lokasi | Kode | Jabatan | Kode | Proyek |
|---|---|---|---|---|---|---|
| D01 | Teknologi Informasi | Jakarta | J01 | Staf Junior | PR01 | Modernisasi ERP Core |
| D02 | Keuangan & Akuntansi | Jakarta | J02 | Analis Senior | PR02 | Audit Kepatuhan Sistem |
| D03 | Sumber Daya Manusia | Bandung | J03 | Kepala Bagian | PR03 | Portal Layanan Karyawan |
| D04 | Pemasaran & Penjualan | Surabaya | J04 | Manajer | PR04 | Analitik Prediktif Pasar |
| D05 | Riset & Inovasi | Yogyakarta |  |  | PR05 | Sistem Keamanan Zero-Trust |

## 4. Aturan dan asumsi simulasi

**Data manual (P001-P030)**
- 30 pegawai dengan NIP berpola `P` + tiga digit, tersebar di lima departemen dan empat jabatan, dengan gaji bervariasi (4,8 juta s.d. 18,5 juta sebelum `UPDATE`).
- Desain uji yang disengaja (tertulis pada komentar skrip):
  - **D01** memiliki gaji tertinggi di data manual, untuk menguji operator `> ALL` pada Q2.
  - **D05** (Riset & Inovasi): pegawai P023-P026 sengaja tidak ditugaskan pada proyek apa pun, untuk menguji `NOT EXISTS` pada Q3 (KU-04).
  - Pegawai P027-P030 sengaja tidak memiliki proyek, untuk menguji hasil `0` pada Q5 (KU-05). Karena seluruh D05 juga tanpa proyek, pegawai bernilai `0` pada Q5 sebenarnya delapan orang: P023-P030 (lihat 5.5).
- Penugasan: 24 baris, 22 pegawai berbeda (P001-P022), P001 dan P003 masing-masing di dua proyek; total 2.490 jam kerja, rata-rata 103,75 jam per penugasan.

**Data uji indeks (G1-G10000)** dibangkitkan deterministik dengan `generate_series(1, 10000)`; tidak ada angka acak, sehingga setiap eksekusi menghasilkan data identik:

| Kolom | Rumus | Efek |
|---|---|---|
| `nip` | `'G' \|\| g` | G1 s.d. G10000 |
| `nama_pegawai` | `'Pegawai ' \|\| g` | Pegawai 1 s.d. Pegawai 10000 |
| `gaji` | `4000000 + (g % 50) * 100000` | 50 nilai gaji, 4.000.000 s.d. 8.900.000, masing-masing tepat 200 pegawai |
| `kode_dept` | `'D0' \|\| ((g % 5) + 1)` | D01-D05, masing-masing tepat 2.000 pegawai |
| `kode_jabatan` | `'J0' \|\| ((g % 4) + 1)` | J01-J04, masing-masing tepat 2.500 pegawai |

Gaji maksimum data uji (8,9 juta) sengaja di bawah gaji senior manual, sehingga P001, P002, P007, P017, dan sebagainya tetap menonjol di atas rata-rata, dan hasil Q2 tetap persis lima baris.

**Operasi DML**
- `UPDATE`: gaji P001 (Budi Santoso) naik 10% karena menangani dua proyek kritis (PR01 dan PR05), dari 18.500.000 menjadi **20.350.000**. Karena itu seluruh hasil query yang melibatkan P001 memakai nilai 20.350.000, bukan 18.500.000.
- `DELETE`: baris uji sementara P022-PR03 (15 jam) disisipkan lalu dihapus. Penugasan asli P022 pada PR04 tidak tersentuh, sehingga jumlah penugasan akhir tetap 24.

**Keamanan dan akses**
- `gaji` dianggap kolom sensitif. Role `staf_hr` hanya boleh membaca `v_pegawai_publik`, yang tidak memuat kolom `gaji`.

## 5. Rekap data

### 5.1 Jumlah baris per tabel

| Tabel | Baris | Keterangan |
|---|---:|---|
| departemen | 5 | D01-D05 |
| jabatan | 4 | J01-J04 |
| proyek | 5 | PR01-PR05 |
| pegawai | 10.030 | 30 manual (P001-P030) + 10.000 uji (G1-G10000) |
| penugasan | 24 | 22 pegawai berbeda, 5 proyek |

Verifikasi setelah memuat data (hasil harus sama persis):

```sql
SELECT 'departemen' AS tabel, COUNT(*) AS n FROM departemen
UNION ALL SELECT 'jabatan',    COUNT(*) FROM jabatan
UNION ALL SELECT 'proyek',     COUNT(*) FROM proyek
UNION ALL SELECT 'pegawai',    COUNT(*) FROM pegawai
UNION ALL SELECT 'penugasan',  COUNT(*) FROM penugasan;

-- jumlah constraint yang dibuat: p = 5, f = 4, c = 3, u = 1
SELECT c.contype, COUNT(*) AS jumlah
FROM   pg_constraint c
JOIN   pg_class t ON t.oid = c.conrelid
WHERE  t.relname IN ('departemen', 'jabatan', 'proyek', 'pegawai', 'penugasan')
  AND  c.contype IN ('p', 'f', 'c', 'u')
GROUP  BY c.contype
ORDER  BY c.contype;
```

### 5.2 Pegawai per departemen

Dihitung setelah `UPDATE` gaji P001:

| Departemen | Pegawai | Manual | Total gaji | Rata-rata gaji | Gaji min | Gaji maks |
|---|---:|---:|---:|---:|---:|---:|
| D01 Teknologi Informasi | 2.007 | 7 | 12.588.350.000,00 | 6.272.222,22 | 4.000.000 | 20.350.000 |
| D02 Keuangan & Akuntansi | 2.006 | 6 | 12.755.400.000,00 | 6.358.624,13 | 4.100.000 | 15.000.000 |
| D03 Sumber Daya Manusia | 2.006 | 6 | 12.943.700.000,00 | 6.452.492,52 | 4.200.000 | 12.500.000 |
| D04 Pemasaran & Penjualan | 2.007 | 7 | 13.153.900.000,00 | 6.554.010,96 | 4.300.000 | 14.000.000 |
| D05 Riset & Inovasi | 2.004 | 4 | 13.328.200.000,00 | 6.650.798,40 | 4.400.000 | 9.800.000 |
| **Seluruh perusahaan** | **10.030** | **30** | **64.769.550.000,00** | **6.457.582,25** | 4.000.000 | 20.350.000 |

Pegawai per jabatan: J01 2.514, J02 2.507, J03 2.505, J04 2.504. Rata-rata gaji seluruh perusahaan (**6.457.582,25**) menjadi pembanding pada Q1 dan Q4.

### 5.3 Penugasan per proyek

| Proyek | Pegawai | Total jam kerja | Anggota |
|---|---:|---:|---|
| PR01 Modernisasi ERP Core | 5 | 615 | P001, P002, P003, P005, P009 |
| PR02 Audit Kepatuhan Sistem | 4 | 400 | P007, P008, P010, P011 |
| PR03 Portal Layanan Karyawan | 6 | 555 | P006, P012, P013, P014, P015, P016 |
| PR04 Analitik Prediktif Pasar | 7 | 690 | P003, P017, P018, P019, P020, P021, P022 |
| PR05 Sistem Keamanan Zero-Trust | 2 | 230 | P001, P004 |
| **Total** | **24** | **2.490** |  |

Pegawai manual yang punya penugasan per departemen: D01 6 dari 7, D02 5 dari 6, D03 5 dari 6, D04 6 dari 7, **D05 0 dari 4**.

### 5.4 Pegawai bergaji tertinggi

| NIP | Nama | Departemen | Gaji |
|---|---|---|---:|
| P001 | Budi Santoso | D01 | 20.350.000,00 |
| P002 | Rina Wijaya | D01 | 16.000.000 |
| P007 | Hendra Gunawan | D02 | 15.000.000 |
| P017 | Joko Susilo | D04 | 14.000.000 |
| P003 | Dimas Pratama | D01 | 13.500.000 |
| P012 | Dewi Anggraini | D03 | 12.500.000 |

### 5.5 Hasil yang diharapkan dari Q1-Q5

| Query | Hasil yang diharapkan |
|---|---|
| Q1 | **5.020 baris**: 20 pegawai manual + 5.000 pegawai uji (yang bergaji >= 6.500.000, yaitu `g % 50` antara 25 dan 49). Baris teratas P001 (20.350.000), P002, P007, P017, P003 |
| Verifikasi KU-03 | `rata_rata_gaji` = 6457582.25 dan `jumlah_baris_q1` = 5020 |
| Q2 | **5 baris**: P001, P002, P007, P017, P003 (gaji > 12.500.000, gaji tertinggi D03 milik P012; P012 sendiri tidak lolos karena `>` bersifat ketat) |
| Q3 | **1 baris**: D05 Riset & Inovasi, Yogyakarta |
| Verifikasi KU-04 | Di dalam transaksi: 2 baris (D05 dan D06 Hukum & Kepatuhan); setelah `ROLLBACK`, D06 hilang |
| Q4 | **2 baris**: D05 (2.004 pegawai, rata-rata 6.650.798,40) lalu D04 (2.007 pegawai, rata-rata 6.554.010,96). D03 (6.452.492,52) hanya sedikit di bawah rata-rata perusahaan sehingga tidak lolos |
| Q5 | **30 baris**: P001 dan P003 = 2 proyek; P002, P004-P022 (20 pegawai) = 1 proyek; **P023-P030 (8 pegawai) = 0** |

Q5 tidak menyertakan pegawai uji karena filter `nip LIKE 'P%'` (NIP uji berawalan `G`).

### 5.6 Pemeriksaan konsistensi

Semua pelanggaran harus 0 (sebagian sudah dijamin constraint, query ini sebagai bukti tambahan):

```sql
SELECT 'penugasan tanpa pegawai' AS pemeriksaan, COUNT(*) AS pelanggaran
FROM   penugasan pn LEFT JOIN pegawai p ON p.nip = pn.nip
WHERE  p.nip IS NULL
UNION ALL
SELECT 'penugasan tanpa proyek', COUNT(*)
FROM   penugasan pn LEFT JOIN proyek pr ON pr.kode_proyek = pn.kode_proyek
WHERE  pr.kode_proyek IS NULL
UNION ALL
SELECT 'pegawai tanpa departemen', COUNT(*)
FROM   pegawai p LEFT JOIN departemen d ON d.kode_dept = p.kode_dept
WHERE  d.kode_dept IS NULL
UNION ALL
SELECT 'pegawai tanpa jabatan', COUNT(*)
FROM   pegawai p LEFT JOIN jabatan j ON j.kode_jabatan = p.kode_jabatan
WHERE  j.kode_jabatan IS NULL
UNION ALL
SELECT 'gaji tidak positif', COUNT(*) FROM pegawai WHERE gaji <= 0
UNION ALL
SELECT 'jam kerja di luar 0-300', COUNT(*) FROM penugasan WHERE jam_kerja NOT BETWEEN 0 AND 300;
```

### 5.7 Status validasi

| Lingkungan | Yang dijalankan | Hasil |
|---|---|---|
| Simulasi Python (data `02_dml.sql` direkonstruksi) | Seluruh angka pada bagian 5: jumlah baris, total dan rata-rata gaji, hasil Q1-Q5 | Dipakai sebagai dasar README ini |
| PostgreSQL 16 (menurut komentar di `06_index.sql`) | `EXPLAIN ANALYZE` sebelum dan sesudah indeks | Tercatat pada berkas; **belum dijalankan ulang** saat README ini disusun |
| PostgreSQL (eksekusi seluruh berkas 00-06) | - | **Belum diverifikasi** untuk README ini; jalankan pemeriksaan 5.1 dan 5.6 setelah memuat data |

## 6. Penjelasan berkas dan contoh query

### 6.1 `01_ddl.sql`: struktur tabel dan uji foreign key

Urutan pembuatan mengikuti dependensi: tabel master (`departemen`, `jabatan`, `proyek`), lalu tabel anak (`pegawai`), lalu tabel penghubung (`penugasan`). Constraint tambahan dipasang dengan `ALTER TABLE` setelah tabel dibuat:

```sql
ALTER TABLE penugasan
    ADD CONSTRAINT chk_jam_kerja_maksimal CHECK (jam_kerja <= 300);

ALTER TABLE departemen
    ADD CONSTRAINT uq_nama_dept UNIQUE (nama_dept);
```

**KU-02: uji pelanggaran foreign key.** Perintah ini sengaja dikomentari di skrip agar eksekusi batch lancar, dan galat berikut tercatat dari pengujian langsung:

| Uji | Perintah | Galat PostgreSQL |
|---|---|---|
| 1 | `INSERT INTO penugasan VALUES ('P999', 'PR01', 40)` | `violates foreign key constraint "fk_penugasan_pegawai"`, `Key (nip)=(P999) is not present in table "pegawai"` |
| 2 | `INSERT INTO pegawai VALUES ('P999', 'Anonim', 5000000, 'D99', 'J01')` | `violates foreign key constraint "fk_pegawai_dept"`, `Key (kode_dept)=(D99) is not present in table "departemen"` |

### 6.2 `02_dml.sql`: pengisian dan perubahan data

Urutan `INSERT` mengikuti dependensi foreign key: departemen, jabatan, proyek, pegawai manual, penugasan, lalu 10.000 pegawai uji:

```sql
INSERT INTO pegawai (nip, nama_pegawai, gaji, kode_dept, kode_jabatan)
SELECT
    'G' || g,
    'Pegawai ' || g,
    4000000 + (g % 50) * 100000,
    'D0' || ((g % 5) + 1),
    'J0' || ((g % 4) + 1)
FROM generate_series(1, 10000) AS g;
```

Operasi `UPDATE` dan `DELETE`:

```sql
UPDATE pegawai
SET gaji = gaji * 1.10
WHERE nip = 'P001';            -- 18.500.000 -> 20.350.000

INSERT INTO penugasan (nip, kode_proyek, jam_kerja)
VALUES ('P022', 'PR03', 15);   -- baris uji sementara

DELETE FROM penugasan
WHERE nip = 'P022' AND kode_proyek = 'PR03';   -- hanya menghapus 1 baris sementara itu
```

Klausa `WHERE` dengan kedua kolom kunci memastikan hanya satu baris yang terhapus; master `pegawai` dan `proyek` tidak terpengaruh.

### 6.3 `03_query.sql`: lima query subquery

#### Q1. Pegawai bergaji di atas rata-rata perusahaan

Subquery menghitung satu nilai skalar `AVG(gaji)`, lalu query utama menyaring baris yang gajinya lebih besar. Operator `>` aman karena `AVG()` tanpa `GROUP BY` selalu mengembalikan tepat satu baris; bila subquery mengembalikan lebih dari satu baris, PostgreSQL menampilkan galat `more than one row returned by a subquery used as an expression`. Subquery ini tidak berkorelasi sehingga dievaluasi sekali dan hasilnya dipakai sebagai konstanta pembanding.

Teknik: *single-row subquery* di klausa `WHERE`.

```sql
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
```

Hasil: 5.020 baris. Karena sekitar separuh baris lolos, planner umumnya tetap memilih `Seq Scan` meskipun ada indeks pada `gaji` (lihat 6.7).

**Verifikasi KU-03.** Menghitung rata-rata dan jumlah baris Q1 secara terpisah sebagai pembanding manual:

```sql
SELECT
    ROUND(AVG(gaji), 2) AS rata_rata_gaji,
    COUNT(*) FILTER (WHERE gaji > (SELECT AVG(gaji) FROM pegawai)) AS jumlah_baris_q1
FROM pegawai;
```

Hasil: `6457582.25` dan `5020`.

#### Q2. Pegawai yang gajinya melampaui seluruh pegawai D03

Subquery mengambil semua gaji pegawai D03, lalu `> ALL` mewajibkan gaji lebih besar dari nilai maksimum himpunan itu (12.500.000, milik P012). Perbedaan dengan `> ANY`: `> ANY` cukup lebih besar dari nilai minimum himpunan. Bila subquery mengembalikan himpunan kosong, `> ALL` bernilai TRUE (seluruh pegawai lolos) sedangkan `> ANY` bernilai FALSE.

Teknik: *multiple-row subquery* dengan operator `> ALL`.

```sql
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
```

Hasil:

| nip | nama_pegawai | nama_dept | gaji |
|---|---|---|---:|
| P001 | Budi Santoso | Teknologi Informasi | 20.350.000,00 |
| P002 | Rina Wijaya | Teknologi Informasi | 16.000.000,00 |
| P007 | Hendra Gunawan | Keuangan & Akuntansi | 15.000.000,00 |
| P017 | Joko Susilo | Pemasaran & Penjualan | 14.000.000,00 |
| P003 | Dimas Pratama | Teknologi Informasi | 13.500.000,00 |

Query inilah yang dipakai sebagai bahan uji `EXPLAIN ANALYZE` pada `06_index.sql`.

#### Q3. Departemen tanpa pegawai yang ditugaskan di proyek mana pun

Untuk tiap baris departemen, subquery berkorelasi mencari pegawai departemen itu yang tercatat di `penugasan`; departemen lolos bila tidak ada satu pun kecocokan. `NOT EXISTS` dipilih daripada `NOT IN` karena bekerja dengan logika dua nilai dan kebal jebakan `NULL` (satu nilai `NULL` pada subquery `NOT IN` membuat seluruh hasil kosong).

Teknik: *correlated subquery* dengan `NOT EXISTS`.

```sql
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
```

Hasil: satu baris, `D05 | Riset & Inovasi | Yogyakarta`.

**Verifikasi KU-04.** Di dalam transaksi, departemen baru `D06` tanpa pegawai disisipkan, Q3 dijalankan ulang untuk membuktikan D06 otomatis terdeteksi, lalu `ROLLBACK` mengembalikan data awal:

```sql
BEGIN;
INSERT INTO departemen (kode_dept, nama_dept, lokasi_dept)
VALUES ('D06', 'Hukum & Kepatuhan', 'Medan');

SELECT d.kode_dept, d.nama_dept, d.lokasi_dept
FROM departemen d
WHERE NOT EXISTS (
    SELECT 1
    FROM pegawai p
    JOIN penugasan pn ON p.nip = pn.nip
    WHERE p.kode_dept = d.kode_dept
)
ORDER BY d.kode_dept;
ROLLBACK;
```

Hasil di dalam transaksi: D05 dan D06.

#### Q4. Departemen dengan rata-rata gaji di atas rata-rata perusahaan

Subquery di klausa `FROM` (*inline view*) menghitung jumlah pegawai, total gaji, dan rata-rata gaji per `kode_dept`; query utama men-*join* hasil agregasi itu dengan `departemen` dan menyaring baris yang rata-ratanya melebihi `AVG(gaji)` perusahaan (subquery skalar di `WHERE`). Query ini memadukan dua jenis subquery dalam satu alur deklaratif.

Teknik: *inline view* + *single-row subquery*.

```sql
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
```

Hasil:

| kode_dept | nama_dept | jumlah_pegawai | total_gaji | rata_gaji_dept |
|---|---|---:|---:|---:|
| D05 | Riset & Inovasi | 2.004 | 13.328.200.000,00 | 6.650.798,40 |
| D04 | Pemasaran & Penjualan | 2.007 | 13.153.900.000,00 | 6.554.010,96 |

#### Q5. Jumlah proyek tiap pegawai manual (termasuk 0)

Untuk setiap pegawai, *scalar subquery* berkorelasi di klausa `SELECT` menghitung baris `penugasan` miliknya. Karena memakai `COUNT(*)`, hasilnya `0` (bukan `NULL`) bila pegawai tidak ada di `penugasan` (KU-05). Konsekuensinya subquery berpotensi dievaluasi per baris (pola N+1) bila tidak dioptimalkan planner; untuk data besar, `LEFT JOIN ... GROUP BY` umumnya lebih efisien, tetapi PK komposit `(nip, kode_proyek)` pada `penugasan` menjaga pencarian tetap cepat.

Teknik: *correlated scalar subquery* di klausa `SELECT`.

```sql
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
```

Hasil: 30 baris. P001 dan P003 = 2; P002 dan P004-P022 = 1; **P023-P030 = 0**. Padanan setara tanpa N+1:

```sql
SELECT p.nip, p.nama_pegawai, COUNT(pn.kode_proyek) AS jumlah_proyek
FROM   pegawai p
LEFT   JOIN penugasan pn ON pn.nip = p.nip
WHERE  p.nip LIKE 'P%'
GROUP  BY p.nip, p.nama_pegawai
ORDER  BY jumlah_proyek DESC, p.nip;
```

### 6.4 `04_view.sql`: dua view

| View | Fungsi | Updatable? |
|---|---|---|
| `v_pegawai_publik` | Menampilkan `nip`, `nama_pegawai`, `kode_dept`, `kode_jabatan` tanpa kolom `gaji` (keamanan, *least privilege*) | Ya, otomatis |
| `v_ringkasan_departemen` | Ringkasan per departemen: jumlah pegawai, total gaji, rata-rata gaji (abstraksi dan agregasi) | Tidak (*read-only*) |

```sql
CREATE OR REPLACE VIEW v_pegawai_publik AS
SELECT nip, nama_pegawai, kode_dept, kode_jabatan
FROM pegawai;

CREATE OR REPLACE VIEW v_ringkasan_departemen AS
SELECT
    d.kode_dept,
    d.nama_dept,
    d.lokasi_dept,
    COUNT(p.nip) AS jumlah_pegawai,
    COALESCE(SUM(p.gaji), 0) AS total_gaji,
    ROUND(COALESCE(AVG(p.gaji), 0), 2) AS rata_rata_gaji
FROM departemen d
LEFT JOIN pegawai p ON d.kode_dept = p.kode_dept
GROUP BY d.kode_dept, d.nama_dept, d.lokasi_dept;
```

`LEFT JOIN` memastikan departemen tanpa pegawai tetap tampil (jumlah 0), dan `COALESCE` mengganti `NULL` hasil agregat menjadi 0.

**Mengapa `v_pegawai_publik` updatable:** merujuk satu tabel dasar, tanpa `DISTINCT`, `GROUP BY`, `HAVING`, `LIMIT`, `UNION`, fungsi agregat, atau window function, dan tiap kolom memetakan satu-ke-satu ke kolom `pegawai` (termasuk PK `nip`). **Mengapa `v_ringkasan_departemen` read-only:** memakai `JOIN`, `GROUP BY`, dan agregasi sehingga perubahan nilai agregat tidak dapat dipetakan balik ke baris individu.

**KU-06: identitas hasil view.** `EXCEPT` antara view dan query aslinya harus menghasilkan 0 baris:

```sql
SELECT * FROM v_ringkasan_departemen ORDER BY kode_dept;

(
    SELECT * FROM v_ringkasan_departemen
    EXCEPT
    SELECT
        d.kode_dept, d.nama_dept, d.lokasi_dept,
        COUNT(p.nip) AS jumlah_pegawai,
        COALESCE(SUM(p.gaji), 0) AS total_gaji,
        ROUND(COALESCE(AVG(p.gaji), 0), 2) AS rata_rata_gaji
    FROM departemen d
    LEFT JOIN pegawai p ON d.kode_dept = p.kode_dept
    GROUP BY d.kode_dept, d.nama_dept, d.lokasi_dept
);
```

Hasil `SELECT *` sama dengan tabel 5.2 (jumlah, total, dan rata-rata per departemen); hasil `EXCEPT` kosong.

**KU-07: pembuktian empiris updatable view.**

```sql
-- A. Lewat v_pegawai_publik: BERHASIL dan tembus ke tabel pegawai
UPDATE v_pegawai_publik SET nama_pegawai = 'Budi Santoso, M.Kom.' WHERE nip = 'P001';
SELECT nip, nama_pegawai FROM pegawai WHERE nip = 'P001';
UPDATE v_pegawai_publik SET nama_pegawai = 'Budi Santoso' WHERE nip = 'P001';   -- dikembalikan
```

```sql
-- B. Lewat v_ringkasan_departemen: GAGAL (dikomentari di skrip)
UPDATE v_ringkasan_departemen SET lokasi_dept = 'Semarang' WHERE kode_dept = 'D01';
-- ERROR:  cannot update view "v_ringkasan_departemen"
-- DETAIL:  Views containing GROUP BY are not automatically updatable.
-- HINT:  To enable updating the view, provide an INSTEAD OF UPDATE trigger or an unconditional ON UPDATE DO INSTEAD rule.
```

Agar view agregat dapat diubah, diperlukan trigger `INSTEAD OF UPDATE` secara eksplisit.

### 6.5 `05_dcl.sql`: kontrol akses *least privilege* (KU-08)

Langkah skrip:

1. **Pembersihan idempotent:** blok `DO $$ ... $$` mencabut hak `staf_hr` (bila role ada), lalu `DROP ROLE IF EXISTS staf_hr`.
2. **Pembuatan role:** `CREATE ROLE staf_hr LOGIN PASSWORD '...'`.
3. **Hak minimal:** `GRANT USAGE ON SCHEMA public` dan `GRANT SELECT ON v_pegawai_publik` saja.
4. **Simulasi** dengan `SET ROLE staf_hr`, lalu `RESET ROLE`.
5. **`REVOKE`** hak `SELECT` pada view, dan di akhir hak dikembalikan sebagai kondisi akhir proyek.

| Uji | Aksi sebagai `staf_hr` | Hasil |
|---|---|---|
| 1 | `SELECT nip, nama_pegawai, kode_dept, kode_jabatan FROM v_pegawai_publik WHERE nip IN ('P001','P002')` | Berhasil, 2 baris |
| 2 | `SELECT nip, nama_pegawai, gaji FROM pegawai LIMIT 3` | Ditolak: `ERROR: permission denied for table pegawai` |
| 3 | `SELECT * FROM v_pegawai_publik LIMIT 3` setelah `REVOKE` | Ditolak: `ERROR: permission denied for view v_pegawai_publik` |

`staf_hr` tetap bisa membaca view meski tidak punya hak pada tabel `pegawai`, karena pada konfigurasi bawaan view dieksekusi dengan hak pemilik view (bukan pemanggil). Itulah yang membuat view menjadi lapisan pembatas kolom `gaji`. Uji 2 dan 3 dikomentari di skrip agar eksekusi batch tidak berhenti pada galat, dan galatnya tercatat dari pengujian langsung.

### 6.6 `06_index.sql`: indeks dan execution plan (KU-09)

Pengukuran dilakukan pada Q2 dalam tiga tahap: `ANALYZE` lalu `EXPLAIN ANALYZE` sebelum indeks, pembuatan indeks, lalu `ANALYZE` dan `EXPLAIN ANALYZE` sesudah indeks.

| Indeks | Definisi | Tujuan |
|---|---|---|
| `idx_pegawai_gaji` | B-Tree pada `(gaji)` | Pengurutan dan filter rentang gaji |
| `idx_pegawai_dept_gaji` | B-Tree komposit `(kode_dept, gaji)` | Filter per departemen sekaligus pencarian nilai maks/min gaji dari ujung indeks |
| `idx_pegawai_jabatan` | B-Tree pada `(kode_jabatan)` | Mempercepat `JOIN` pada foreign key |

### 6.7 Perbandingan execution plan (catatan di berkas)

| Aspek | Sebelum indeks | Sesudah indeks |
|---|---|---|
| Akses tabel `pegawai` | 2x `Seq Scan` (10.030 baris dipindai; 2.006 baris D03 di subquery) | `Index Only Scan Backward` pada `idx_pegawai_dept_gaji` (`Limit 1`, `Heap Fetches: 0`) lalu `Index Scan Backward` pada `idx_pegawai_gaji` |
| Pengurutan | `Sort` di memori (quicksort, 25 kB) | Tidak ada; urutan sudah dari B-Tree |
| Estimasi biaya | sekitar 245,14 | sekitar 56,40 |
| Waktu eksekusi | sekitar 3,465 ms | sekitar 0,390 ms (turun sekitar 88%) |

Catatan selektivitas: bila indeks diuji pada Q1 (`gaji > AVG(gaji)`), sekitar 50% baris lolos sehingga planner tetap memilih `Seq Scan`; membaca halaman tabel secara berurutan lebih murah daripada lompatan acak lewat indeks.

**Analisis *trade-off*:**

| Aspek | Penjelasan |
|---|---|
| Biaya penulisan | Setiap `INSERT` pada `pegawai` memperbarui 4 B-Tree (`pegawai_pkey` + 3 indeks), menambah latensi dan ruang disk |
| `UPDATE` | Perubahan kolom `gaji` atau `kode_dept` memperbarui entri indeks dan dapat menghambat optimasi HOT (*Heap-Only Tuples*) |
| `DELETE` | Entri mati harus ditandai di semua indeks terkait |
| Tidak layak diindeks | Kolom berkardinalitas sangat rendah (misalnya boolean atau jenis kelamin), dan tabel referensi kecil seperti `jabatan` (4 baris) |

### 6.8 Daftar kasus uji

| Kode | Deskripsi | Berkas | Hasil yang diharapkan |
|---|---|---|---|
| KU-01 | Skrip DDL dapat dijalankan ulang | `01_ddl.sql` | Tidak ada galat saat dijalankan berulang |
| KU-02 | Pelanggaran foreign key ditolak | `01_ddl.sql` | Galat FK untuk NIP `P999` dan departemen `D99` |
| KU-03 | Jumlah baris Q1 sesuai hitungan manual | `03_query.sql` | `jumlah_baris_q1` = 5020 |
| KU-04 | Q3 mendeteksi departemen tanpa penugasan | `03_query.sql` | D05; D05 dan D06 dalam transaksi uji |
| KU-05 | Q5 menampilkan 0 untuk pegawai tanpa proyek | `03_query.sql` | P023-P030 bernilai 0 |
| KU-06 | Hasil view identik dengan query asli | `04_view.sql` | `EXCEPT` = 0 baris |
| KU-07 | Pembuktian updatable vs read-only view | `04_view.sql` | `UPDATE` view publik berhasil, view agregat gagal |
| KU-08 | Akses `staf_hr` sesuai *least privilege* | `05_dcl.sql` | View berhasil, tabel dan view setelah `REVOKE` ditolak |
| KU-09 | Perbandingan execution plan sebelum dan sesudah indeks | `06_index.sql` | `Seq Scan` + `Sort` berubah menjadi akses berindeks |

### 6.9 Indeks fitur SQL

| Fitur | Dipakai di |
|---|---|
| `PRIMARY KEY` (tunggal dan komposit), `FOREIGN KEY` dengan `CASCADE`/`RESTRICT` | `01_ddl.sql` |
| `CHECK`, `UNIQUE`, `ALTER TABLE ... ADD CONSTRAINT` | `01_ddl.sql` |
| `generate_series`, `INSERT ... SELECT`, `UPDATE`, `DELETE` | `02_dml.sql` |
| Subquery baris tunggal (`>`) | Q1, Q4 (`WHERE`) |
| Subquery baris jamak (`> ALL`) | Q2 |
| Subquery berkorelasi (`NOT EXISTS`) | Q3 |
| Inline view di `FROM` | Q4 |
| Scalar subquery di `SELECT` | Q5 |
| `COUNT(*) FILTER (WHERE ...)` | Verifikasi KU-03 |
| Transaksi `BEGIN` ... `ROLLBACK` | Verifikasi KU-04 |
| `LEFT JOIN`, `COALESCE`, `GROUP BY` | `v_ringkasan_departemen` |
| `EXCEPT` | KU-06 |
| `CREATE ROLE`, `GRANT`, `REVOKE`, `SET ROLE`, `RESET ROLE` | `05_dcl.sql` |
| Blok `DO $$ ... $$` (PL/pgSQL) | `05_dcl.sql` |
| `CREATE INDEX ... USING btree`, indeks komposit | `06_index.sql` |
| `ANALYZE`, `EXPLAIN ANALYZE` | `06_index.sql` |

## 7. Pemecahan masalah

| Gejala | Penyebab dan solusi |
|---|---|
| `ERROR: relation "pegawai" does not exist` saat menjalankan `02_dml.sql` atau berikutnya | `01_ddl.sql` belum dijalankan, atau dijalankan di database lain. Pastikan semua berkas dijalankan berurutan pada database yang sama |
| `ERROR: relation "v_pegawai_publik" does not exist` saat `05_dcl.sql` | `04_view.sql` belum dijalankan (atau `01_ddl.sql` dijalankan ulang yang ikut menghapus view). Jalankan ulang `04_view.sql` dahulu |
| `ERROR: duplicate key value violates unique constraint "pegawai_pkey"` | `02_dml.sql` dijalankan dua kali tanpa mengulang `01_ddl.sql`. Jalankan `01_ddl.sql` lebih dulu untuk mengosongkan tabel |
| `ERROR: permission denied to create role` | Akun yang dipakai bukan superuser dan tidak punya hak `CREATEROLE`. Jalankan `05_dcl.sql` sebagai `postgres` |
| `ERROR: role "staf_hr" cannot be dropped because some objects depend on it` | Role masih memiliki hak atau objek di database lain. Cabut hak di database tersebut atau gunakan `DROP OWNED BY staf_hr` di sana, lalu ulangi |
| Sesi terus berjalan sebagai `staf_hr` setelah ada galat di tengah `05_dcl.sql` | `SET ROLE` belum dikembalikan. Jalankan `RESET ROLE;` |
| `EXPLAIN ANALYZE` pada mesin Anda tidak sama dengan catatan di `06_index.sql` | Wajar: angka biaya dan waktu bergantung perangkat keras, versi, dan statistik. Bentuk rencana juga bisa berbeda (lihat catatan di bagian 9) |
| Hasil Q1 berubah jumlahnya | `UPDATE` gaji P001 sudah atau belum dijalankan memengaruhi rata-rata. Jumlah 5.020 berlaku setelah `02_dml.sql` utuh dijalankan |

## 8. Mengubah data uji

Seluruh data uji berasal dari satu statement `generate_series` pada `02_dml.sql`. Mengubah parameternya akan mengubah hampir semua angka pada bagian 5:

| Parameter | Arti | Nilai saat ini |
|---|---|---|
| `generate_series(1, N)` | Jumlah pegawai uji | N = 10000 |
| `g % 50` | Jumlah nilai gaji berbeda | 50 (4.000.000 s.d. 8.900.000) |
| `* 100000` | Selisih antar nilai gaji | 100.000 |
| `4000000 +` | Gaji dasar | 4.000.000 |
| `g % 5` | Sebaran departemen | 5 departemen (harus sesuai D01-D05) |
| `g % 4` | Sebaran jabatan | 4 jabatan (harus sesuai J01-J04) |

Aturan agar desain uji tetap valid:
- Jaga agar gaji maksimum data uji tetap di bawah gaji senior manual (12,5 juta ke atas), kalau tidak hasil Q2 akan memuat pegawai `G*`.
- Jika jumlah departemen atau jabatan ditambah, tambahkan dulu barisnya di tabel master sebelum mengubah `g % 5` atau `g % 4`, karena foreign key akan menolak kode yang belum ada.
- Setelah mengubah data, jalankan ulang `ANALYZE pegawai;` agar rencana eksekusi memakai statistik terbaru.

## 9. Catatan

- `00_normalisasi.sql` hanya berisi satu `SELECT` yang mencetak status; analisis normalisasi pada bagian 3 disusun dari skema tabel.
- Header `06_index.sql` menyebut dirinya `06_indeks.sql`; hanya perbedaan penamaan di komentar, tidak memengaruhi eksekusi.
- Komentar Q1 menyebut rata-rata sekitar 6.458.599, sedangkan perhitungan ulang dari data memberi **6.457.582,25**. Selisihnya kecil dan tidak mengubah isi hasil Q1; jalankan query verifikasi KU-03 untuk nilai pastinya pada instalasi Anda.
- Komentar desain uji menyebut hanya P027-P030 yang bernilai 0 pada Q5. Sesuai data, P023-P026 (seluruh D05) juga tidak punya penugasan sehingga ikut bernilai 0.
- Catatan rencana eksekusi "sesudah indeks" pada `06_index.sql` menunjukkan `> ALL` diubah menjadi pencarian nilai maksimum lewat `Limit 1`. Sepengetahuan saya PostgreSQL biasanya mengeksekusi `> ALL (subquery)` sebagai *SubPlan* dan tidak otomatis menulis ulangnya menjadi `MAX`, jadi bentuk rencana di mesin Anda bisa berbeda dari catatan. Bila ingin pola seperti catatan, tulis ulang predikatnya menjadi `p.gaji > (SELECT MAX(gaji) FROM pegawai WHERE kode_dept = 'D03')`. Hasilnya sama selama D03 punya pegawai; pada himpunan kosong, `> ALL` bernilai TRUE sedangkan perbandingan dengan `MAX` (NULL) tidak meloloskan baris.
- Password role `staf_hr` tertulis langsung di `05_dcl.sql` dan hanya layak untuk pembelajaran. Pada lingkungan nyata, atur password di luar skrip (misalnya lewat `\password`).
- Tabel `penugasan` tidak memiliki indeks khusus pada `kode_proyek`. Pencarian per `nip` sudah dilayani PK komposit; bila nanti sering mencari penugasan per proyek pada data besar, pertimbangkan indeks pada `kode_proyek`.
- Seluruh data (nama, gaji, penugasan) bersifat fiktif untuk keperluan pembelajaran; kemiripan dengan orang nyata adalah kebetulan.
