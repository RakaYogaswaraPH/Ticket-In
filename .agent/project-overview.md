# Project Overview for AI Agents — Brisk IT Helpdesk (Headless Zammad)

Dokumen ini dirancang khusus sebagai **sumber konteks utama bagi AI Coding Agent** yang bekerja di repositori ini. Bacalah dokumen ini terlebih dahulu sebelum mengubah kode, konfigurasi Docker, atau routing.

---

## 1. Identitas & Tujuan Proyek

- **Nama Aplikasi UI**: **Brisk** — Portal Layanan IT Helpdesk & Ticketing (generik, ditujukan untuk berbagai instansi pemerintah, institusi pendidikan, rumah sakit, maupun perusahaan; **jangan** mengikat kode atau teks ke satu nama instansi tertentu).
- **Konsep Arsitektur**: **Headless Zammad**.
  - Mesin backend menggunakan **Zammad v7.2+** resmi yang dijalankan lewat Docker Compose.
  - Penambahan fitur bisnis/API dilakukan melalui *selective per-file bind mount* di `Zammad-Backend/`.
  - Antarmuka pengguna (Desktop & Mobile) dibangun ulang sepenuhnya sebagai SPA modern di `Zammad-Frontend/` menggunakan **Svelte 5 (Runes)**, **SvelteKit 3 (`adapter-static`)**, dan **Tailwind CSS v4**.
  - Seluruh lalu lintas pengguna keluar-masuk lewat **satu port publik (`zammad-frontend`)**.

---

## 2. Peta Workspace & Tanggung Jawab Direktori

```text
Zammad/
├── .agent/project-overview.md    # Dokumen konteks AI Agent ini
├── docs/
│   ├── assets/                   # Aset SVG banner & logo Zammad untuk README
│   ├── STRUKTUR_PROYEK.md        # Penjelasan mendalam seluruh folder & modul
│   └── PANDUAN_INSTALASI.md      # Panduan instalasi & deployment server
├── Makefile                      # Orkestrasi utama (up, down, build-fe, dev-fe, check-fe, restart-be, migrate)
├── docker-compose.override.yml   # Sumber kebenaran (canonical) override Docker dengan relative path
├── .env.example                  # Template variabel environment
├── zammad-docker-compose/        # Clone upstream resmi github.com/zammad/zammad-docker-compose
├── Zammad-Backend/               # Overlay Ruby on Rails (28 file kustom)
└── Zammad-Frontend/              # SPA Svelte 5 + Tailwind v4 + Multi-stage Dockerfile + Nginx proxy
```

---

## 3. Aturan Jaringan, Port, & Docker Compose

1. **Single Public Entrypoint**:
   - Container `zammad-frontend` (`nginx:alpine`) mengekspos `${FRONTEND_PORT:-3000}:80`.
   - `Zammad-Frontend/nginx.conf` melayani bundle SPA SvelteKit untuk semua route UI dan me-*reverse-proxy* `^/(api|graphql|auth|ws|assets)` ke `http://zammad-nginx:8080` di jaringan internal Docker.
2. **Isolasi Port Zammad Bawaan**:
   - Di `docker-compose.override.yml`, `zammad-nginx` memakai `ports: !override` ke `${ZAMMAD_BACKEND_BIND:-127.0.0.1:8000}:${NGINX_PORT:-8080}`.
   - Jangan menghapus `!override`, karena tanpanya Docker Compose akan menggabungkan (*append*) port `0.0.0.0:8080` dari `docker-compose.yml` bawaan ke publik.
3. **Alur Sinkronisasi `docker-compose.override.yml`**:
   - `zammad-docker-compose/.gitignore` mengabaikan `docker-compose.override.yml`.
   - Oleh sebab itu, selalu edit `docker-compose.override.yml` di **root proyek**, lalu jalankan `make sync-config` (otomatis dipanggil oleh `make up`, `make config`, `make build-fe`, `make restart-be`).
   - Selalu gunakan **relative path** (`../Zammad-Backend/...` dan `../Zammad-Frontend`) agar proyek portabel di mesin mana pun.
4. **Larangan Mengedit Upstream**:
   - **JANGAN PERNAH** memodifikasi `zammad-docker-compose/docker-compose.yml` agar `git pull` update resmi Zammad tetap bersih.

---

## 4. Arsitektur & Konvensi `Zammad-Backend/` (Ruby on Rails)

### Pola Ekstensi Aman-Upgrade
- **Selective Per-File Mount**: Jangan pernah me-*mount* seluruh direktori seperti `app/controllers` atau `db/migrate` ke `/opt/zammad/...` karena akan menyembunyikan file inti Zammad di dalam image. Setiap file baru di `Zammad-Backend/` **wajib** didaftarkan satu per satu di `x-custom-backend.volumes` pada `docker-compose.override.yml`.
- **Runtime Model Injection**: Jangan menimpa `app/models/ticket.rb` atau `app/models/user.rb`. Gunakan `Zammad-Backend/config/initializers/brisk_hooks.rb` (`Rails.application.config.to_prepare`) untuk menyuntikkan *concern*, asosiasi `has_many`, atau `prepend` modul seperti `SingleSessionEnforcement`.

### Daftar Fitur & Endpoint Kustom Utama
- **SLA Analytics & Live Timer** (`app/controllers/sla_reports_controller.rb`, `config/routes/sla_reports.rb`, `app/models/ticket/sets_close_time.rb`):
  - `GET /api/v1/sla_reports/summary`
  - `GET /api/v1/sla_reports/chart_data`
  - `GET /api/v1/sla_reports/tickets`
  - `GET /api/v1/sla_reports/filters_meta`
  - `GET /api/v1/sla_reports/ticket_sla/:id`
- **Multi-Channel Agent Rating — Web & Telegram** (`app/models/ticket_rating.rb`, `app/controllers/ticket_ratings_controller.rb`, `app/models/ticket/triggers_rating.rb`, `lib/telegram_rating_handler.rb`, `db/migrate/20261019100000_create_ticket_ratings.rb`):
  - `GET /api/v1/ticket_ratings/:ticket_id`
  - `POST /api/v1/ticket_ratings`
  - `GET /api/v1/agent_rating/:user_id`
  - Webhook Telegram dicegat di `app/controllers/channels_telegram_controller.rb` untuk callback `rate:*` dan `rate_skip:*` serta state komentar `Rails.cache` (`tg_rating_waiting:<chat_id>`).
- **Live Dashboard & Activity Stream** (`app/controllers/ticket_open_count_controller.rb`, `app/controllers/activity_stream_controller.rb`, `lib/stats/ticket_*.rb`):
  - `GET /api/v1/ticket_open_count`
  - `POST /api/v1/activity_stream/clear` (dan `DELETE /api/v1/activity_stream`)
- **Profile, Hover Card, Ticket Participants & Admin User Deletion** (`app/controllers/custom_profile_controller.rb`, `app/controllers/permissions_controller.rb`):
  - `PUT /api/v1/profile`
  - `GET /api/v1/user_hover_card/:id`
  - `GET /api/v1/ticket_users/:ticket_id`
  - `DELETE /api/v1/admin/users/:id`
  - `GET /api/v1/permissions`
- **Keamanan**:
  - `lib/single_session_enforcement.rb`: Menolak login jika user masih memiliki sesi persisten aktif (`updated_at > 12.hours.ago`), dan menghapus semua sesi persisten user saat logout.
  - `lib/rack/middleware/secure_context.rb`: Memblokir pola SQLi, XSS, LFI/Path Traversal, dan Null-byte di URL/query dengan HTTP 403 JSON + memasang security headers.

---

## 5. Arsitektur & Konvensi `Zammad-Frontend/` (Svelte 5 + Tailwind v4)

- **Svelte 5 Runes**: Mode runes dipaksa aktif di `vite.config.ts`. Selalu gunakan `$state`, `$derived`, `$derived.by`, `$effect`, dan `$props` (jangan gunakan sintaks Svelte 4 `export let` atau `$:` pada komponen baru).
- **Import Alias**: Gunakan `#lib/...` (dikonfigurasi di `package.json` `"imports"`), misalnya `import { api } from '#lib/api/client.js';`.
- **HTTP Client & CSRF**: Semua panggilan API wajib melewati `api` (`src/lib/api/client.ts`), yang otomatis mengelola `credentials: 'include'`, header `X-CSRF-Token` dari `/api/v1/signshow`, dan auto-retry bila CSRF token kedaluwarsa.
- **Autentikasi & Peran (`src/lib/stores/auth.svelte.ts`)**:
  - Menyediakan `auth.user`, `auth.roles`, `auth.isAuthenticated`, `auth.isAdmin`, `auth.isAgent`, `auth.isCustomer`, `auth.primaryRole`, dan `auth.displayName`.
- **Dual Experience (Desktop & Mobile)**:
  - `src/routes/+layout.svelte` otomatis mengarahkan perangkat mobile (`isMobileDevice()`) ke `/mobile/*` kecuali user memilih mode Desktop (`isDesktopModeForced()`).
  - Saat menambah alur utama bagi pelanggan/petugas, pertimbangkan dampaknya baik di route desktop (`src/routes/...`) maupun mobile (`src/routes/mobile/...`).
- **Sanitasi Konten**: Konten HTML artikel tiket wajib disanitasi menggunakan utilitas di `src/lib/utils/sanitize.ts` (`isomorphic-dompurify`).
- **Desain Visual**: Mengacu pada token CSS di `src/routes/layout.css` (latar hangat `#FAF9F6`, teks `#18181B`, aksen primer `#FF3E00`).
- **Dev Proxy**: `vite.config.ts` mem-proxy `/api`, `/graphql`, `/auth`, `/assets`, dan `/ws` ke `ZAMMAD_DEV_PROXY_TARGET` (default `http://127.0.0.1:8000`, selaras dengan `zammad-nginx`).

---

## 6. Larangan Keras & Aturan Penting (`AGENTS.md` & Guardrails)

1. **Jangan Menyembunyikan Error Email / SMTP**: Jangan pernah memodifikasi kode backend atau frontend untuk menyembunyikan error pengiriman email atau melewati verifikasi email. Masalah email diselesaikan melalui konfigurasi SMTP/IMAP di Admin UI (`/settings/email`).
2. **Jangan Hardcode Path Lokal atau Nama Instansi**: Pertahankan relative path di konfigurasi Docker dan jaga copywriting/dokumentasi tetap netral agar cocok dipakai oleh instansi mana pun.
3. **Selalu Verifikasi Sebelum Selesai**:
   - Setelah mengubah konfigurasi Docker/mount: jalankan `make config`.
   - Setelah mengubah kode frontend: jalankan `make check-fe` (`svelte-check`) dan `npm --prefix Zammad-Frontend run build`.
   - Setelah mengubah kode backend (saat container aktif): jalankan `make restart-be` (dan `make migrate` bila ada migrasi baru).
