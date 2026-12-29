# Laporan Static Security Audit — Brisk IT Helpdesk (Zammad Headless + SvelteKit)

- **Tanggal Audit**: 2026-12-29
- **Metode**: Static Code Analysis & Automated Dependency Scan (Read-Only)
- **Status Perubahan Kode**: **Tidak ada** file kode/konfigurasi yang diubah (sesuai instruksi, menunggu konfirmasi).

---

## 1. Ringkasan Eksekutif & Scope Audit

### Scope yang Diaudit
- `Zammad-Backend/` (seluruh 28 file Ruby overlay: controllers, models, policies, routes, initializers, migrations, lib/middleware)
- `Zammad-Frontend/` (SvelteKit 5, `src/`, `nginx.conf`, `Dockerfile`, `vite.config.ts`, `package.json`, `.env.example`)
- `docker-compose.override.yml`
- `.env.example`
- `Makefile`

### Scope yang Diabaikan
- `zammad-docker-compose/` (upstream)
- `node_modules/`
- `vendor/`
- `dist/` (serta artefak build `build/` dan `.svelte-kit/`)
- `.git/`

### Ringkasan Temuan

| Tingkat Keparahan | Jumlah | ID Temuan |
| --- | :---: | --- |
| **Critical** | 2 | `CRIT-01`, `CRIT-02` |
| **High** | 5 | `HIGH-01`, `HIGH-02`, `HIGH-03`, `HIGH-04`, `HIGH-05` |
| **Medium** | 8 | `MED-01`, `MED-02`, `MED-03`, `MED-04`, `MED-05`, `MED-06`, `MED-07`, `MED-08` |
| **Low / Informational** | 3 | `LOW-01`, `LOW-02`, `LOW-03` |
| **Total** | **18** | — |

### Kontrol Keamanan Positif yang Sudah Baik
- **Tidak ditemukan Command Injection**: Pemindaian pada seluruh file Ruby di `Zammad-Backend/` tidak menemukan penggunaan `system`, `exec`, `Open3`, `IO.popen`, `eval`, maupun `constantize`.
- **Tidak ditemukan Hardcoded Credentials maupun CORS `*`**: Tidak ada API key, private key, atau header `Access-Control-Allow-Origin: *` yang tertanam di kode sumber maupun konfigurasi.
- **Dependensi Frontend Bersih**: `npm audit` pada `Zammad-Frontend/` melaporkan **0 kerentanan** dari 312 paket.
- **Penyimpanan Sesi & CSRF yang Baik**: Frontend menggunakan cookie sesi `HttpOnly` (`credentials: 'include'`) dan menyimpan token CSRF hanya di memori modul JavaScript (`Zammad-Frontend/src/lib/api/client.ts:13`), bukan di `localStorage` atau `sessionStorage`.
- **Sanitasi HTML Tiket**: Isi HTML artikel tiket disanitasi menggunakan `isomorphic-dompurify` (`Zammad-Frontend/src/lib/utils/sanitize.ts:7-14`) sebelum dirender dengan `{@html}`.
- **Isolasi Backend Nginx**: `docker-compose.override.yml:65-67` sudah menggunakan `!override` untuk membatasi `zammad-nginx` ke `127.0.0.1:8000` sehingga tidak terekspos langsung ke jaringan publik.

---

## 2. Hasil Dependency & Automated Security Scan

### `Zammad-Frontend` (`npm --prefix Zammad-Frontend audit --json`)
| Kategori | Jumlah Kerentanan |
| --- | :---: |
| Critical | 0 |
| High | 0 |
| Moderate | 0 |
| Low | 0 |
| Info | 0 |
| **Total** | **0** |

- Total dependensi dipindai: **312** (90 prod, 152 dev, 89 optional).

### `Zammad-Backend` (`bundler-audit` / `brakeman`)
- `Zammad-Backend/` adalah overlay per-file Rails yang di-mount ke image Zammad upstream, sehingga tidak memiliki `Gemfile`/`Gemfile.lock` mandiri di dalam folder ini.
- Binary `ruby`, `bundle`, `bundler-audit`, dan `brakeman` tidak tersedia di lingkungan host lokal.
- **Rekomendasi**: Jalankan `brakeman` dan `bundle-audit` di pipeline CI atau di dalam container `zammad-railsserver` terhadap gabungan overlay dan `Gemfile.lock` upstream.

---

## 3. Temuan Critical

### `[CRIT-01]` Broken Access Control — Penghapusan Seluruh Log Aktivitas Global oleh Non-Admin
- **Lokasi**:
  - `Zammad-Backend/app/controllers/activity_stream_controller.rb:4, 34-48` (`POST/DELETE /api/v1/activity_stream/clear`)
  - `Zammad-Backend/app/controllers/ticket_open_count_controller.rb:4, 54-68` (`POST/DELETE /api/v1/ticket_open_count/clear_activity`)
  - `Zammad-Backend/app/policies/controllers/ticket_open_count_controller_policy.rb:3-5`
  - `Zammad-Backend/config/routes/ticket_open_count.rb:7-8`
- **Deskripsi**:
  Kedua endpoint pembersihan log hanya menerapkan `prepend_before_action :authentication_check` tanpa pemeriksaan otorisasi role (tidak memanggil `authorize!` dan tidak memverifikasi hak Admin), lalu langsung mengeksekusi `ActivityStream.delete_all` secara global. Pengecekan role di frontend (`Zammad-Frontend/src/routes/activity-logs/+page.svelte:226`) hanya menyembunyikan tampilan antarmuka dan tidak melindungi endpoint API.
- **Dampak**:
  Pengguna terautentikasi dengan role apa pun—termasuk `Customer`—dapat menghapus seluruh catatan aktivitas (`activity_streams`) sistem secara permanen, menyebabkan hilangnya jejak audit operasional dan menyulitkan investigasi insiden keamanan.
- **Solusi**:
  1. Terapkan otorisasi ketat khusus Admin (mis. `current_user.permissions?('admin')` atau `authenticate_and_authorize!` dengan Pundit policy khusus action `clear?`) pada `ActivityStreamController#clear`.
  2. Hapus endpoint duplikat `clear_activity` dari `TicketOpenCountController` dan route terkait di `config/routes/ticket_open_count.rb:7` (atau terapkan otorisasi Admin yang identik).

### `[CRIT-02]` Server-Side Request Forgery (SSRF) & Risiko Eksfiltrasi API Key pada AI Assistant
- **Lokasi**:
  - `Zammad-Backend/app/controllers/ai_chat_controller.rb:67-141, 1028-1041, 1149-1180, 1246-1247`
- **Catatan Deployment**:
  File `ai_chat_controller.rb`, `ai_chat_controller_policy.rb`, dan `config/routes/ai_chat.rb` saat ini ada di `Zammad-Backend/`, namun **belum di-mount** di `docker-compose.override.yml`. Temuan ini **wajib diperbaiki sebelum modul diaktifkan/di-mount**.
- **Deskripsi**:
  1. `admin_update` dan `admin_test` menerima `base_url` sembarang tanpa validasi allowlist host maupun pemblokiran alamat IP privat, loopback, link-local, atau metadata cloud (`169.254.169.254`, serta layanan internal Docker seperti `zammad-elasticsearch:9200`, `zammad-postgresql:5432`, `zammad-redis:6379`, dan `host.docker.internal`).
  2. Pada `admin_test` (baris 110–112), jika `input['api_key']` kosong, server tetap menggunakan `current['api_key']` yang tersimpan dan mengirimkannya dalam header `Authorization: Bearer ...` ke `base_url` baru yang diinputkan.
  3. Pesan error pada baris 1247 menyertakan `host`, `port`, dan detail exception jaringan (`e.message`), yang membantu pemetaan layanan internal.
- **Dampak**:
  Akun Admin yang terkompromi (atau dieksploitasi melalui kerentanan lain seperti XSS/CSRF) dapat mengarahkan server untuk mengakses layanan internal jaringan Docker/host maupun endpoint metadata cloud, serta memicu pengiriman API key provider AI tersimpan ke host eksternal.
- **Solusi**:
  1. Validasi `base_url` secara ketat: wajib skema `https` untuk provider publik, lakukan resolusi DNS dan blokir seluruh CIDR non-publik (`127.0.0.0/8`, `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `169.254.0.0/16`, `0.0.0.0/8`, `::1`, `fc00::/7`, `fe80::/10`). Jika diperlukan gateway lokal (seperti 9router), gunakan allowlist eksplisit melalui environment variable server.
  2. Pada `admin_test`, jangan pernah mengirim `api_key` tersimpan apabila `base_url` yang diuji berbeda dari `base_url` tersimpan.
  3. Kembalikan pesan error generik untuk kegagalan koneksi jaringan dan simpan detail teknis hanya di log server.

---

## 4. Temuan High

### `[HIGH-01]` IDOR / Broken Access Control pada Endpoint Ticket Ratings & Agent Summary
- **Lokasi**:
  - `Zammad-Backend/app/controllers/ticket_ratings_controller.rb:4, 7-51` (`GET /api/v1/ticket_ratings/:ticket_id`)
  - `Zammad-Backend/app/controllers/ticket_ratings_controller.rb:131-194` (`GET /api/v1/agent_rating/:user_id`)
  - `Zammad-Backend/app/policies/controllers/ticket_ratings_controller_policy.rb:3-5`
- **Deskripsi**:
  1. `TicketRatingsController#show` tidak memanggil `authorize!(ticket, :show?)` maupun memeriksa apakah `current_user` adalah pemilik tiket. Pengguna `Customer` dapat mengakses `ticket_id` milik pengguna lain dan melihat nomor tiket, status close, daftar petugas beserta **email petugas** (baris 44), dan isi komentar rating milik customer lain (baris 24).
  2. `TicketRatingsController#agent_summary` dapat diakses oleh pengguna `Customer` dengan `user_id` sembarang, dan mengembalikan **email agent** (baris 181) serta 50 ulasan terakhir lengkap dengan `customer_name`, `ticket_id`, `ticket_number`, `ticket_title`, dan `comment` milik customer lain (baris 151–164). Ini juga mem-bypass pembatasan privasi `can_see_ticket_details` yang sebenarnya sudah diterapkan pada `CustomProfileController#profile_detail:409-433`.
- **Dampak**:
  Kebocoran data pribadi (email petugas, nama customer lain) dan informasi tiket lintas customer/departemen (nomor tiket, judul tiket, isi ulasan).
- **Solusi**:
  1. Panggil `authorize!(ticket, :show?)` pada `TicketRatingsController#show` dan hapus field `email` untuk pengguna non-admin.
  2. Pada `agent_summary`, sembunyikan `email`, `ticket_id`, `ticket_number`, `ticket_title`, dan `customer_name` kecuali pemanggil adalah Admin atau agent yang bersangkutan sendiri.

### `[HIGH-02]` IDOR pada Telegram Rating Callback & Penanganan Webhook Token Lemah
- **Lokasi**:
  - `Zammad-Backend/lib/telegram_rating_handler.rb:30-131` (`handle_callback`)
  - `Zammad-Backend/app/controllers/channels_telegram_controller.rb:63-95` (`webhook`, baris 69)
  - `Zammad-Backend/config/initializers/brisk_hooks.rb:150-154`
- **Deskripsi**:
  1. `TelegramRatingHandler.handle_callback` memproses data callback `rate:<ticket_id>:<agent_id>:<rating>` dan `rate_skip:<ticket_id>:<agent_id>` tanpa memverifikasi bahwa `chat_id` pengirim sesuai dengan `ticket.preferences[:telegram][:chat_id]` dan tanpa memastikan `agent_id` termasuk dalam `TicketRating.participating_agents(ticket)`. Penggunaan `find_or_initialize_by` (baris 88) juga memungkinkan penimpaan rating yang sudah tersimpan, serta cabang `rate_skip:` mengembalikan `ticket.number` (baris 66) dan daftar petugas tiket tersebut.
  2. `ChannelsTelegramController#webhook:69` membandingkan `callback_token` menggunakan operator `!=` (tidak constant-time). Token yang dihasilkan hanya sepanjang 10 byte base64 / ~80-bit (`SecureRandom.urlsafe_base64(10)`) dan ditempatkan pada URL path (berisiko tercatat di access log reverse proxy), bukan menggunakan mekanisme header `X-Telegram-Bot-Api-Secret-Token`.
- **Dampak**:
  Pihak lain di Telegram berpotensi memalsukan atau menimpa penilaian tiket milik customer lain, menilai user non-agent, serta mengetahui nomor tiket dan petugas yang menangani tiket lain.
- **Solusi**:
  1. Pada `handle_callback`, wajib verifikasi `chat_id.to_s == ticket_chat_id.to_s`, validasi `agent_id` terhadap `TicketRating.participating_agents(ticket).map(&:id)`, dan cegah perubahan jika rating untuk pasangan `(ticket_id, agent_id)` sudah ada.
  2. Gunakan `ActiveSupport::SecurityUtils.secure_compare` untuk verifikasi token webhook, tingkatkan entropi token (`SecureRandom.urlsafe_base64(32)`), dan aktifkan validasi header `X-Telegram-Bot-Api-Secret-Token`.

### `[HIGH-03]` Bypass Otorisasi Group-Level Zammad pada `AIChatController`, `SlaReportsController`, dan `CustomProfileController`
- **Lokasi**:
  - `Zammad-Backend/app/controllers/ai_chat_controller.rb:489-495, 525-583, 802-885, 1087-1119`
  - `Zammad-Backend/app/controllers/sla_reports_controller.rb:331-371, 465-487`
  - `Zammad-Backend/app/policies/controllers/sla_reports_controller_policy.rb:6-8`
  - `Zammad-Backend/app/controllers/custom_profile_controller.rb:181-194, 211-351, 452-468`
- **Deskripsi**:
  Dalam model otorisasi Zammad, hak akses Agent dibatasi per **Group** (`read`, `change`, `full`). Namun:
  - `AIChatController` menggunakan `Ticket.all` / `Ticket.find_by` untuk semua `staff_user?` tanpa memanggil `authorize!(ticket, :show?)` / `authorize!(ticket, :update?)` atau scope group. Agent dengan izin read-only atau akses terbatas pada satu Group dapat membaca catatan internal, membalas, mengubah group/owner/prioritas, dan menutup tiket pada Group lain melalui AI Co-Pilot.
  - `SlaReportsController#ticket_sla` dan `filtered_closed_tickets` hanya memeriksa `is_staff` tanpa verifikasi akses group terhadap tiket target.
  - `CustomProfileController#hover_card`, `users_overview`, dan `profile_detail` menampilkan daftar judul tiket dari semua group tanpa memfilter hak akses group milik viewer.
- **Dampak**:
  Eskalasi hak akses horizontal/vertikal antar departemen: Agent terbatas dapat membaca dan/atau memodifikasi tiket milik group sensitif (seperti HR, Finance, atau Security) di luar kewenangannya.
- **Solusi**:
  1. Gunakan `TicketPolicy::Scope.new(current_user, Ticket).resolve` (atau filter `group_id: current_user.group_ids_access('read')`) untuk seluruh query daftar tiket.
  2. Wajib panggil `authorize!(ticket, :show?)` sebelum menampilkan detail tiket dan `authorize!(ticket, :update?)` sebelum melakukan mutasi tiket (termasuk di `execute_confirmed_action!`).

### `[HIGH-04]` Paparan Plaintext AI API Key pada JSON Response Admin & Penyimpanan Tanpa Enkripsi
- **Lokasi**:
  - `Zammad-Backend/app/controllers/ai_chat_controller.rb:45-64` (baris 60), `95-101` (baris 98), `1004-1026`
  - `Zammad-Frontend/src/routes/settings/ai-assistant/+page.svelte:143, 194, 466`
- **Deskripsi**:
  Teks bantuan di UI (`+page.svelte:466`) menyatakan bahwa API Key *"tidak pernah dikirim ke browser pengguna"*. Namun pada kenyataannya, `AIChatController#admin_show` (baris 60) dan `admin_update` (baris 98) mengembalikan field `api_key` dalam bentuk plaintext penuh di response JSON ke browser. Selain itu, `api_key` disimpan sebagai plaintext JSON di tabel `settings` PostgreSQL.
- **Dampak**:
  Jika sesi admin terpapar, terjadi XSS di halaman admin, atau backup database/log respons bocor, API key provider AI pihak ketiga (Google AI Studio / OpenAI / 9router) dapat langsung diambil dan disalahgunakan (pembebanan kuota/biaya).
- **Solusi**:
  1. Hapus field `api_key` dari JSON response `admin_show` dan `admin_update`; cukup kembalikan `has_api_key` dan `api_key_masked`.
  2. Di frontend, hanya kirim `api_key` saat admin memasukkan key baru atau menandai `clear_api_key: true`.
  3. Enkripsi secret sebelum disimpan di database (mis. menggunakan `ActiveSupport::MessageEncryptor` dengan kunci dari environment/credentials).

### `[HIGH-05]` Unsafe File Upload — SVG Tanpa Sanitasi pada Branding Publik & Tidak Ada Validasi Magic-Byte pada User Banner
- **Lokasi**:
  - `Zammad-Backend/app/controllers/custom_profile_controller.rb:50-51, 98-105, 135-139, 581-597, 681-705`
  - `Zammad-Frontend/src/routes/settings/branding/+page.svelte:228-247`
  - `Zammad-Frontend/src/lib/utils/attachments.ts:6-113`
- **Deskripsi**:
  1. `CustomProfileController::SAFE_IMAGE_DATA_URL` (baris 50) mengizinkan `data:image/svg+xml;base64,...` untuk `logo_data_url` dan `favicon_data_url` tanpa sanitasi XML/SVG (berisiko mengandung elemen `<script>`, event handler, atau `<foreignObject>`). Data tersebut disajikan secara publik tanpa autentikasi melalui `GET /api/v1/branding`.
  2. `save_user_banner_store!` (baris 681–705) hanya memeriksa prefix string `data:image/...;base64,` menggunakan regex tanpa memvalidasi magic bytes biner asli maupun melakukan re-encoding gambar. `show_banner` (baris 135–139) menyajikannya dengan `disposition: 'inline'` dan `Cache-Control: public, max-age=3600` tanpa header `Content-Security-Policy: sandbox`.
  3. Daftar allowlist/blocklist ekstensi lampiran tiket (`attachments.ts:6-113`) hanya divalidasi di sisi client (Svelte) tanpa validasi padanan di `Zammad-Backend/`.
- **Dampak**:
  Potensi Stored XSS jika file SVG branding berbahaya dibuka langsung atau disalahgunakan; penyimpanan dan penyajian file polyglot/non-gambar pada fitur banner yang di-cache publik; serta bypass pembatasan ekstensi lampiran bila request dikirim langsung ke API backend.
- **Solusi**:
  1. Tolak `image/svg+xml` pada upload branding (atau lakukan sanitasi XML ketat dan rasterisasi ke PNG).
  2. Validasi magic bytes biner gambar banner di server (mis. menggunakan gem `marcel`) dan lakukan re-encoding gambar (mis. `MiniMagick`/`ruby-vips`).
  3. Pada `show_banner`, gunakan `Cache-Control: private, max-age=3600` dan tambahkan header `Content-Security-Policy: default-src 'none'; sandbox`.
  4. Tambahkan validasi lampiran di sisi server jika pembatasan ekstensi merupakan kebijakan keamanan wajib.

---

## 5. Temuan Medium

### `[MED-01]` Enumerasi Pengguna & Kebocoran Metrik Operasional Global
- **Lokasi**:
  - `Zammad-Backend/app/controllers/custom_profile_controller.rb:124-199, 353-474` (`user_banner/:id`, `user_hover_card/:id`, `user_profile/:id`)
  - `Zammad-Backend/app/controllers/ticket_open_count_controller.rb:12-52` (`GET /api/v1/ticket_open_count`)
- **Deskripsi**:
  Pengguna `Customer` dapat mengiterasi parameter `:id` untuk memanen direktori pengguna (nama, role, banner, dan ulasan staff). Selain itu, `ticket_open_count#index` dapat diakses oleh `Customer` dan mengembalikan metrik tiket global sistem (`open_count`, `total_count`, serta durasi SLA tercepat dan terlambat).
- **Dampak**:
  Pengungkapan struktur/direktori pengguna dan metrik beban kerja operasional helpdesk kepada pihak eksternal/non-staff.
- **Solusi**:
  Batasi akses `Customer` pada `user_profile`, `user_hover_card`, dan `user_banner` hanya ke profil dirinya sendiri atau staff yang berinteraksi pada tiket miliknya. Batasi `ticket_open_count#index` khusus untuk staff, atau batasi metriknya hanya ke tiket milik `current_user` untuk `Customer`.

### `[MED-02]` Indirect Prompt Injection & Riwayat Percakapan `assistant` dari Client pada AI Assistant
- **Lokasi**:
  - `Zammad-Backend/app/controllers/ai_chat_controller.rb:157-169, 178-200, 549, 562-582, 1101`
- **Deskripsi**:
  Judul tiket dan isi artikel yang berasal dari input pengguna eksternal disisipkan langsung ke dalam `system_prompt` (`build_live_context`) dan output tool (`run_ticket_detail_tool`) tanpa isolasi batas data. Selain itu, endpoint `chat` menerima array `messages` dari client termasuk pesan dengan role `assistant`, dan belum menerapkan rate limiting per pengguna.
- **Dampak**:
  Konten tiket berbahaya dapat memengaruhi ringkasan/rekomendasi AI Co-Pilot bagi Agent (indirect prompt injection); client juga dapat memalsukan konteks percakapan atau menghabiskan kuota API LLM.
- **Solusi**:
  Isolasi data tiket dalam blok data terstruktur dengan penegasan eksplisit bahwa isi tersebut adalah data non-instruksi, simpan/validasi riwayat percakapan di sisi server (minimal batasi/tandatangani turn `assistant`), dan terapkan rate limiting per pengguna pada `/api/v1/ai_chat`.

### `[MED-03]` Perubahan Password & Email Profil Tanpa Verifikasi Password Saat Ini
- **Lokasi**:
  - `Zammad-Backend/app/controllers/custom_profile_controller.rb:57-74` (`PUT /api/v1/profile`)
  - `Zammad-Frontend/src/routes/profile/+page.svelte`
  - `Zammad-Frontend/src/routes/mobile/profile/+page.svelte`
- **Deskripsi**:
  Endpoint `PUT /api/v1/profile` mengizinkan pembaruan `email` dan `password` hanya bermodalkan sesi aktif, tanpa meminta verifikasi `current_password` dan tanpa melakukan rotasi sesi setelah password berubah.
- **Dampak**:
  Jika sesi pengguna sempat diakses pihak lain (perangkat ditinggalkan terbuka atau session hijacking sementara), pengambilalihan akun permanen dapat dilakukan dengan segera.
- **Solusi**:
  Wajibkan dan verifikasi `current_password` melalui `Auth` sebelum mengubah `password` atau `email`, lalu rotasi session ID setelah password diperbarui.

### `[MED-04]` Weak Content-Security-Policy (CSP), Server Banner Disclosure, & `hooks.server.ts` Tidak Aktif
- **Lokasi**:
  - `Zammad-Frontend/nginx.conf:17-21, 27-38`
  - `Zammad-Frontend/src/hooks.server.ts:23-56`
  - `Zammad-Frontend/src/routes/+layout.ts:1` (`export const ssr = false;`)
  - `Zammad-Frontend/src/app.html:7-26`
- **Deskripsi**:
  Header CSP di `nginx.conf:17` hanya menetapkan `frame-ancestors 'self' moz-extension: chrome-extension:;` tanpa directive perlindungan skrip/resource seperti `default-src`, `script-src`, `object-src`, atau `base-uri`. Konfigurasi Nginx juga belum menonaktifkan `server_tokens off;` dan belum menyertakan `Strict-Transport-Security` untuk deployment HTTPS. Selain itu, `hooks.server.ts` (yang menetapkan `X-Frame-Options: DENY`) tidak pernah dijalankan di produksi karena proyek dibangun sebagai static SPA (`@sveltejs/adapter-static`, `ssr = false`).
- **Dampak**:
  Tidak adanya pembatasan CSP penuh mengurangi perlindungan *defense-in-depth* terhadap XSS; versi Nginx terekspos pada header HTTP; keberadaan `hooks.server.ts` berisiko menimbulkan asumsi keliru bahwa header keamanannya aktif di produksi.
- **Solusi**:
  1. Terapkan CSP penuh di `nginx.conf` (mis. `default-src 'self'; script-src 'self' 'sha256-...'; object-src 'none'; base-uri 'self'; frame-ancestors 'self'`).
  2. Pindahkan skrip inline tema pada `app.html:7-26` ke file eksternal atau gunakan hash SHA-256 pada `script-src`.
  3. Tambahkan `server_tokens off;` pada `nginx.conf`, aktifkan terminasi TLS + header `Strict-Transport-Security` di reverse proxy produksi, dan selaraskan/bersihkan `hooks.server.ts`.

### `[MED-05]` Container Nginx Berjalan Sebagai `root`, Unpinned Base Image, & Bind Mount Backend Read-Write
- **Lokasi**:
  - `Zammad-Frontend/Dockerfile:4-5, 18-25`
  - `docker-compose.override.yml:12-52, 70-79`
  - `.env.example:18`
- **Deskripsi**:
  1. `Zammad-Frontend/Dockerfile` menggunakan `FROM nginx:alpine`, sehingga proses master Nginx berjalan sebagai `root` pada port 80. Tag image juga mengambang (`node:24-alpine`, `nginx:alpine`) tanpa pin versi spesifik atau digest SHA-256.
  2. `docker-compose.override.yml:15-52` me-mount seluruh file Ruby overlay `Zammad-Backend/` dalam mode read-write (`:z`), bukan read-only (`:ro,z`). Service `zammad-frontend` juga belum menerapkan hardening container (`cap_drop: [ALL]`, `security_opt: [no-new-privileges:true]`, `read_only: true`).
  3. Pada `.env.example:18`, baris `# VERSION=7.2.0-0000` dikomentari sehingga mudah ter-deploy dengan tag mengambang.
  4. `zammad-frontend` mempublikasikan HTTP polos (`${FRONTEND_PORT:-3000}:80`) — aman untuk development lokal atau di belakang TLS proxy, tetapi tidak boleh diekspos langsung ke internet tanpa HTTPS.
- **Dampak**:
  Jika container terkompromi, risiko kerusakan lebih besar (*blast radius* tinggi), termasuk potensi modifikasi langsung kode sumber Ruby di host melalui bind mount read-write, serta risiko ketidakstabilan/supply-chain dari base image yang tidak di-pin.
- **Solusi**:
  1. Gunakan image non-root `nginxinc/nginx-unprivileged:<pinned-version>` (port 8080) dan pin versi/digest untuk Node, Nginx, dan Zammad.
  2. Ubah seluruh mount file di `docker-compose.override.yml:15-52` menjadi `:ro,z`.
  3. Tambahkan `security_opt: [no-new-privileges:true]` dan `cap_drop: [ALL]` pada service `zammad-frontend`.
  4. Pastikan deployment produksi selalu menempatkan terminasi TLS/HTTPS di depan `zammad-frontend`.

### `[MED-06]` Unescaped SQL `ILIKE` Wildcards, Unvalidated `timezone_default`, serta Penggunaan `.to_unsafe_h` / Interpolasi `Arel.sql`
- **Lokasi**:
  - `Zammad-Backend/app/controllers/sla_reports_controller.rb:46, 112, 163-168, 192-198, 269-272`
  - `Zammad-Backend/app/controllers/custom_profile_controller.rb:77, 545, 607-612`
  - `Zammad-Backend/app/controllers/ai_chat_controller.rb:69, 107, 159`
- **Deskripsi**:
  1. `SlaReportsController#tickets:270-271` tidak memanggil `SqlHelper.quote_like` pada `params[:query]`, sehingga karakter wildcard SQL (`%`, `_`) tidak di-escape.
  2. `CustomProfileController#update_branding:607-612` menyimpan `params[:timezone_default]` dan `params[:locale_default]` tanpa validasi allowlist. Nilai timezone tidak valid akan menyebabkan error SQL `AT TIME ZONE` (HTTP 500) pada `SlaReportsController#chart_data:163-168`.
  3. Beberapa controller menggunakan `.to_unsafe_h` dan interpolasi integer ke dalam `Arel.sql(...)`. Saat ini aman dari SQL Injection maupun Mass Assignment karena adanya konversi `.to_i` dan ekstraksi key manual, namun pola ini rentan terhadap regresi saat pengembangan lanjutan.
- **Dampak**:
  Potensi penurunan performa query akibat wildcard `ILIKE`, gangguan ketersediaan (HTTP 500) pada laporan SLA jika timezone tidak valid tersimpan, dan peningkatan risiko regresi keamanan di masa depan.
- **Solusi**:
  1. Gunakan `SqlHelper.quote_like` pada `SlaReportsController#tickets`.
  2. Validasi `timezone_default` terhadap `TZInfo::Timezone.all_identifiers` dan `locale_default` terhadap allowlist bahasa yang didukung.
  3. Ganti `.to_unsafe_h` dengan strong parameters (`params.permit(...)`) dan gunakan `ActiveRecord::Base.sanitize_sql_array` alih-alih interpolasi string dalam `Arel.sql`.

### `[MED-07]` Keterbatasan Middleware `SecureContext` & Log Injection via `X-Forwarded-For`
- **Lokasi**:
  - `Zammad-Backend/lib/rack/middleware/secure_context.rb:6-21, 50-79`
- **Deskripsi**:
  Middleware `SecureContext` hanya memeriksa `PATH_INFO` dan `QUERY_STRING` dengan satu kali URL-decode (tidak memeriksa body JSON POST/PUT), berpotensi menimbulkan false positive pada query pencarian normal, serta `log_security_alert` (baris 74–78) mencatat nilai mentah `HTTP_X_FORWARDED_FOR`, `PATH_INFO`, dan `QUERY_STRING` tanpa sanitasi karakter kontrol/newline (`\r`, `\n`).
- **Dampak**:
  Potensi pemalsuan baris log (log injection/forging) pada Rails log serta celah blind-spot bila middleware ini dianggap sebagai perlindungan utama.
- **Solusi**:
  Sanitasi karakter kontrol/CR/LF sebelum logging, gunakan IP terpercaya dari `ActionDispatch::Request#remote_ip` dengan konfigurasi trusted proxies, dan posisikan middleware ini hanya sebagai lapisan tambahan di luar parameterized queries serta output encoding.

### `[MED-08]` Full-Table Session Scan (`SingleSessionEnforcement`) & Unbounded `Thread.new` pada Callback Model
- **Lokasi**:
  - `Zammad-Backend/lib/single_session_enforcement.rb:47-50, 105-112, 129-140, 146-152, 160-167`
  - `Zammad-Backend/app/models/ticket_rating.rb:37-40`
  - `Zammad-Backend/app/models/ticket/sets_close_time.rb:18-21`
- **Deskripsi**:
  1. `SingleSessionEnforcement` melakukan pembacaan dan deserialisasi seluruh baris tabel `ActiveRecord::SessionStore::Session` pada setiap login (di dalam `user.with_lock`), logout, dan `signshow`.
  2. `TicketRating#update_agent_stats` dan `Ticket::SetsCloseTime#broadcast_dashboard_stats_update` membuat `Thread.new { sleep 0.5; Stats.generate }` tanpa batas jumlah thread, tanpa debounce, dan tanpa manajemen koneksi eksplisit (`connection_pool.with_connection`) setiap kali tiket atau rating berubah.
- **Dampak**:
  Risiko kelelahan connection pool database, perlambatan autentikasi, dan kerentanan DoS aplikasi ketika terjadi banyak sesi anonim atau lonjakan pembaruan tiket secara bersamaan.
- **Solusi**:
  1. Simpan pemetaan `user_id -> session_id` di Redis/`Rails.cache` atau kolom terindeks di database agar tidak perlu full-table scan.
  2. Ganti pemanggilan `Thread.new` dengan background job yang di-debounce (mis. menggunakan lock di cache / ActiveJob).

---

## 6. Temuan Low / Informational

### `[LOW-01]` Defense-in-Depth pada `{@html}` di `AiChatWidget` & Konfigurasi `DOMPurify`
- **Lokasi**:
  - `Zammad-Frontend/src/lib/components/ai/AiChatWidget.svelte:389-417, 568`
  - `Zammad-Frontend/src/lib/utils/sanitize.ts:7-14`
- **Deskripsi**:
  `formatMessageHtml` sudah memanggil `escapeHtml(raw)` terlebih dahulu sehingga aman dari injeksi HTML langsung saat ini, namun output HTML hasil regex belum dilewatkan melalui `sanitizeHtml` (DOMPurify). Selain itu, `sanitize.ts` belum menetapkan opsi `ALLOW_DATA_ATTR: false`, pembatasan atribut `style`, maupun penambahan otomatis `rel="noopener noreferrer"` pada tautan eksternal.
- **Solusi**:
  Lewatkan hasil `formatMessageHtml` melalui `sanitizeHtml`, dan perketat opsi `DOMPurify` pada `sanitize.ts`.

### `[LOW-02]` Pengungkapan Pesan Exception Internal (`e.message`) pada Response API
- **Lokasi**:
  - `Zammad-Backend/app/controllers/activity_stream_controller.rb:47`
  - `Zammad-Backend/app/controllers/ticket_open_count_controller.rb:67`
  - `Zammad-Backend/app/controllers/custom_profile_controller.rb:531, 616, 630`
  - `Zammad-Backend/app/controllers/sla_reports_controller.rb:87, 97`
  - `Zammad-Backend/app/controllers/ai_chat_controller.rb:140, 220, 264, 1247`
  - `Zammad-Backend/app/controllers/channels_telegram_controller.rb:24, 34`
- **Deskripsi**:
  Sejumlah blok `rescue => e` mengembalikan `e.message` mentah langsung ke client dalam response JSON.
- **Solusi**:
  Catat detail exception lengkap di `Rails.logger.error` dan kembalikan pesan error generik yang aman kepada pengguna.

### `[LOW-03]` Drift Konfigurasi `docker-compose.override.yml` untuk Modul AI Chat & Kebersihan Kode Minor
- **Lokasi**:
  - `docker-compose.override.yml:12-52`
  - `Zammad-Backend/app/controllers/ai_chat_controller.rb`
  - `Zammad-Frontend/src/lib/components/brand/PoweredByZammad.svelte:11-12`
- **Deskripsi**:
  File `ai_chat_controller.rb`, `ai_chat_controller_policy.rb`, dan `config/routes/ai_chat.rb` berada di `Zammad-Backend/`, tetapi belum terdaftar dalam volume mount di `docker-compose.override.yml`. Pastikan modul tersebut **tidak** di-mount atau diaktifkan sebelum temuan `CRIT-02`, `HIGH-03`, dan `HIGH-04` diselesaikan. Selain itu, tautan eksternal pada `PoweredByZammad.svelte:12` disarankan memakai `rel="noopener noreferrer"` secara eksplisit.

---

## 7. Prioritas Roadmap Perbaikan

| Prioritas | Target Waktu | Temuan |
| --- | --- | --- |
| **P0 (Segera / Sebelum Rilis)** | Hari ini / Sprint aktif | `CRIT-01`, `CRIT-02`, `HIGH-01`, `HIGH-02`, `HIGH-03`, `HIGH-04`, `HIGH-05` |
| **P1 (Jangka Pendek)** | Sprint berikutnya | `MED-01`, `MED-02`, `MED-03`, `MED-04`, `MED-05`, `MED-06`, `MED-07`, `MED-08` |
| **P2 (Hardening & Hygiene)** | Berkelanjutan | `LOW-01`, `LOW-02`, `LOW-03`, serta integrasi `brakeman` & `bundle-audit` di CI |
