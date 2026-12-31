# Final Project IPSD: Time-Windowed Cloud Data Platform

Pipeline data gempa bumi: API USGS → PySpark di Google Colab → Supabase → dashboard Streamlit.

## Pembagian Tugas

| Anggota | Peran | File | Branch |
|---|---|---|---|
| **Rifki** | Ingestion & Time-Window, koordinasi QA dan laporan | `notebooks/ingestion.ipynb` | `main` |
| **Daffa** | Spark & Warehouse | `sql/schema.sql`, `notebooks/transform_load.ipynb` | `daffa` |
| **Vicky** | Dashboard & Deployment | `app.py`, `requirements.txt`, `.streamlit/config.toml` | `vicky` |

### Rifki: Ingestion & Time-Window

1. Mengambil data gempa dari API USGS untuk 1–12 Desember 2026 (UTC), dipecah per hari.
2. Menangani pagination, timeout, dan rate limit API.
3. Meratakan JSON mentah, menyamakan tipe data, dan mendokumentasikan skema dari data mentah ke Spark.
4. Menguji batas jendela waktu serta membandingkan jendela 12 hari dan 30 hari.
5. Menyerahkan file data (`.jsonl`) ke Daffa dan mengelola repositori.
6. Menguji pipeline dari awal sampai akhir (ingestion, database, dashboard) dan menyusun matriks uji QA.
7. Laporan: diagram arsitektur, analisis batas UTC, dan analisis skalabilitas.
8. Menyatukan dan menyunting laporan kemajuan serta laporan akhir.

### Daffa: Spark & Warehouse

1. Membuat proyek Supabase dan tabelnya dengan `schema.sql`.
2. Menyaring data dengan PySpark dan mencatat alasan setiap data yang ditolak.
3. Menambahkan kategori magnitudo, kategori kedalaman, waktu, dan wilayah.
4. Memuat data ke Supabase dengan UPSERT, lalu mengisi tabel ringkasan dan audit.
5. Menguji run ulang tanpa ID ganda dan memberikan connection string ke Vicky lewat chat pribadi.
6. Laporan: analisis kualitas data dan alasan penolakan.

### Vicky: Dashboard & Deployment

1. Menghubungkan `app.py` ke Supabase melalui Streamlit Secrets.
2. Menyediakan filter tanggal, wilayah, magnitudo, kedalaman, dan tsunami/alert/tipe event.
3. Menampilkan KPI, tren waktu, distribusi, wilayah teratas, peta, tabel data, dan riwayat run.
4. Men-deploy dashboard ke Streamlit Community Cloud dan menambahkan URL-nya ke README ini.
5. Menguji berbagai kombinasi filter pada dashboard yang sudah di-deploy.
6. Laporan: temuan analitik dari dashboard.

## Urutan Pengerjaan

Rifki (data) → Daffa (database terisi) → Vicky (dashboard) → laporan bersama.

Setiap anggota meng-commit bagiannya dengan akun GitHub sendiri. Password dan connection string tidak boleh di-commit.
