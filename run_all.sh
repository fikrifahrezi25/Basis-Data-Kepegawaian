#!/usr/bin/env bash
set -e

DB_NAME="db_kepegawaian_t7"
mkdir -p output

echo "1. Membuat ulang database bersih: $DB_NAME ..."
psql -U postgres -c "DROP DATABASE IF EXISTS $DB_NAME;"
psql -U postgres -c "CREATE DATABASE $DB_NAME;"

echo "2. Menjalankan 00_normalisasi.sql ..."
psql -U postgres -d $DB_NAME -f 00_normalisasi.sql > output/00_normalisasi.txt

echo "3. Menjalankan 01_ddl.sql ..."
psql -U postgres -d $DB_NAME -f 01_ddl.sql > output/01_ddl.txt

echo "4. Menjalankan 02_dml.sql ..."
psql -U postgres -d $DB_NAME -f 02_dml.sql > output/02_dml.txt

echo "5. Menjalankan 03_query.sql ..."
psql -U postgres -d $DB_NAME -f 03_query.sql > output/03_query.txt

echo "6. Menjalankan 04_view.sql ..."
psql -U postgres -d $DB_NAME -f 04_view.sql > output/04_view.txt

echo "7. Menjalankan 05_dcl.sql ..."
psql -U postgres -d $DB_NAME -f 05_dcl.sql > output/05_dcl.txt

echo "8. Menjalankan 06_indeks.sql ..."
psql -U postgres -d $DB_NAME -f 06_indeks.sql > output/06_indeks.txt

echo "Selesai! Seluruh hasil tersimpan di folder output/."
