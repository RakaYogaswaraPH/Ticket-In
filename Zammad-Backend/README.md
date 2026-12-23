# Zammad-Backend — Modul Ekstensi & API Tambahan

Folder ini menyimpan seluruh kode kustom **Ruby on Rails** yang memperkaya mesin utama Zammad tanpa mengotori *image* Docker resminya. Semua file di sini disuntikkan ke dalam container `zammad-railsserver`, `zammad-scheduler`, dan `zammad-websocket` menggunakan **selective per-file bind mount** di [`../docker-compose.override.yml`](../docker-compose.override.yml).

## Apa Saja Isi Folder Ini?

- **Laporan & Pelacak SLA** (`app/controllers/sla_reports_controller.rb`, `app/models/ticket/sets_close_time.rb`) — Menyajikan ringkasan kepatuhan SLA, grafik tren harian, distribusi waktu pengerjaan, dan kalkulasi durasi tutup tiket.
- **Sistem Rating Petugas Web & Telegram** (`app/models/ticket_rating.rb`, `app/controllers/ticket_ratings_controller.rb`, `lib/telegram_rating_handler.rb`, `app/models/ticket/triggers_rating.rb`) — Mengelola ulasan bintang 1–5 beserta komentar pelanggan dari web maupun obrolan Bot Telegram.
- **Metrik Dashboard & Log Aktivitas** (`app/controllers/ticket_open_count_controller.rb`, `app/controllers/activity_stream_controller.rb`, `lib/stats/*`) — Menyediakan angka statistik tiket *live* dan fitur pembersihan log aktivitas.
- **Profil, Hover Card & Manajemen User** (`app/controllers/custom_profile_controller.rb`, `app/controllers/permissions_controller.rb`) — Endpoint pembaruan profil, kartu ringkas profil (*hover card*), daftar partisipan tiket, serta penghapusan user oleh admin.
- **Keamanan & Sesi Tunggal** (`lib/rack/middleware/secure_context.rb`, `lib/single_session_enforcement.rb`) — Proteksi terhadap SQLi/XSS/Path Traversal serta pencegahan satu akun dipakai login bersamaan di dua perangkat.
- **Runtime Hook Aman-Upgrade** (`config/initializers/brisk_hooks.rb`) — Menyambungkan relasi dan *concern* ke model `Ticket`, `User`, serta `SessionsController` saat aplikasi menyala tanpa menimpa file model inti Zammad.

## Dokumentasi Terkait

- Penjelasan lengkap setiap file: [`../docs/STRUKTUR_PROYEK.md`](../docs/STRUKTUR_PROYEK.md)
- Panduan instalasi server & operasional: [`../docs/PANDUAN_INSTALASI.md`](../docs/PANDUAN_INSTALASI.md)
