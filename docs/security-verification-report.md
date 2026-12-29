# Laporan Automated Security Verification / QA Integration Test — Brisk IT Helpdesk

- **Tanggal Eksekusi**: 2026-12-29
- **Referensi Audit**: [security-audit-static.md](file:///home/kestrel_callahan/Desktop/Zammad/docs/security-audit-static.md)
- **Test Suite**: [security-verification.test.mjs](file:///home/kestrel_callahan/Desktop/Zammad/tests/security-verification.test.mjs) (`node --test`)
- **Lingkungan Lokal**:
  - Frontend (Nginx SPA + Reverse Proxy): `http://localhost:3000` (HTTP 200)
  - Backend internal (Zammad Nginx): `http://127.0.0.1:8000` (HTTP 200)
  - Dev server Vite (`localhost:5173`): Tidak aktif saat pengujian
- **Status Perubahan Kode Produksi**: **Tidak ada** file kode atau konfigurasi produksi yang diubah.

---

## 1. Ringkasan Hasil Pengujian

| Metrik | Jumlah |
| --- | :---: |
| Total Test | **45** |
| **PASS** | **21** |
| **FAIL** | **18** |
| **SKIPPED** | **6** *(menunggu kredensial test / opt-in burst test)* |
| Durasi Eksekusi | ~1,58 detik |

### Ringkasan per Kategori

| Suite | Pass | Fail | Skip | Catatan Utama |
| --- | :---: | :---: | :---: | --- |
| 1. Live HTTP Headers, Cookie Flags & CORS | 5 | 7 | 0 | `HttpOnly` & `SameSite=Lax` aktif; `OPTIONS` preflight mengembalikan `ACAO: *` dan terdapat duplikasi header CSP / `X-XSS-Protection` |
| 2. Live Unauthenticated Access Control | 11 | 0 | 0 | Seluruh endpoint terproteksi menolak akses tanpa autentikasi (`401`/`403`) dan route AI Chat yang belum di-mount aman (`404`/`401`/`403`) |
| 3. Static RBAC & Authorization Guard (Backend) | 0 | 7 | 0 | Seluruh gap otorisasi utama dari audit statis (`CRIT-01`, `HIGH-01` s.d. `HIGH-04`) terkonfirmasi belum diperbaiki |
| 4. Input Escaping, Sanitization & File Upload | 5 | 2 | 0 | Sanitasi frontend (`DOMPurify`), allowlist lampiran, dan validasi password lulus; hardening upload server-side (`HIGH-05`) belum lengkap |
| 5. Rate Limiting Configuration | 0 | 2 | 1 | Belum ada `limit_req` di Nginx maupun throttle login/`Rack::Attack` di overlay backend; uji live `429` di-skip (opt-in) |
| 6. Authenticated QA Integration Tests | 0 | 0 | 5 | Di-skip karena kredensial test (`QA_CUSTOMER_*`, `QA_AGENT_*`, `QA_OTHER_TICKET_ID`) belum diberikan |

---

## 2. Tabel Detail Hasil Verifikasi

### Suite 1 — Live HTTP Security Headers, Cookie Flags & CORS
| Test Case | Status | Keterangan |
| --- | :---: | --- |
| Frontend `GET /` memiliki `X-Content-Type-Options: nosniff` | **PASS** | Header terpasang |
| Frontend `GET /` memiliki `Referrer-Policy` & `Permissions-Policy` | **PASS** | `strict-origin-when-cross-origin` & `camera=(), microphone=(), geolocation=()` |
| Frontend `GET /` memiliki `X-Frame-Options` | **FAIL** | Tidak ditemukan pada response halaman statis `/` |
| Frontend `GET /` memiliki CSP lengkap (`default-src`, `script-src`, `object-src`) | **FAIL** | Hanya `frame-ancestors 'self' moz-extension: chrome-extension:;` |
| Frontend `GET /` memiliki `Strict-Transport-Security` (HSTS) | **FAIL** | Tidak ada (wajar untuk HTTP lokal, wajib aktif di HTTPS produksi) |
| Frontend `GET /` tidak membocorkan versi Nginx | **FAIL** | Header `Server: nginx/1.31.11` terekspos |
| Proxy `/api/v1/signshow` bebas duplikasi CSP / `X-XSS-Protection` | **FAIL** | Terkirim **2 header CSP** dan **2 header `X-XSS-Protection`** yang saling bertentangan (`0` dari Rails vs `1; mode=block` dari Nginx) |
| Session cookie memiliki flag `HttpOnly` | **PASS** | Cookie `_zammad_session_*` memiliki `httponly` |
| Session cookie memiliki flag `SameSite=Lax/Strict` | **PASS** | Cookie `_zammad_session_*` memiliki `samesite=lax` |
| Session cookie memiliki flag `Secure` | **FAIL** | Tidak ada di HTTP lokal (wajib aktif pada deployment HTTPS produksi) |
| Backend internal `GET /api/v1/signshow` tanpa versi Nginx | **PASS** | Header `Server: nginx` (tanpa nomor versi) |
| CORS menolak origin asing (`GET` & `OPTIONS`) | **FAIL** | `GET` tidak mengirim `ACAO`, **namun `OPTIONS` preflight ke `/api/v1/branding` dan `/api/v1/signshow` mengembalikan `Access-Control-Allow-Origin: *`** (temuan baru dari uji live!) |

### Suite 2 — Live Unauthenticated Access Control
| Test Case | Status | Keterangan |
| --- | :---: | --- |
| `GET /api/v1/tickets` | **PASS** | Menolak akses tanpa autentikasi (`401`/`403`) |
| `GET /api/v1/activity_stream` | **PASS** | Menolak akses tanpa autentikasi (`401`/`403`) |
| `POST /api/v1/activity_stream/clear` | **PASS** | Menolak akses tanpa autentikasi (`401`/`403`) |
| `GET /api/v1/sla_reports/summary` | **PASS** | Menolak akses tanpa autentikasi (`401`/`403`) |
| `GET /api/v1/permissions` | **PASS** | Menolak akses tanpa autentikasi (`401`/`403`) |
| `GET /api/v1/users_overview` | **PASS** | Menolak akses tanpa autentikasi (`401`/`403`) |
| `GET /api/v1/ticket_open_count` | **PASS** | Menolak akses tanpa autentikasi (`401`/`403`) |
| `GET /api/v1/ticket_ratings/1` | **PASS** | Menolak akses tanpa autentikasi (`401`/`403`) |
| `GET /api/v1/agent_rating/1` | **PASS** | Menolak akses tanpa autentikasi (`401`/`403`) |
| `GET /api/v1/user_profile/1` | **PASS** | Menolak akses tanpa autentikasi (`401`/`403`) |
| Route AI Chat belum di-mount (`/api/v1/ai_chat/*`) | **PASS** | Mengembalikan `404` / `401` / `403` |

### Suite 3 — Static RBAC & Authorization Guard (Backend Overlay)
| Test Case | Status | Ref | Keterangan |
| --- | :---: | --- | --- |
| `ActivityStreamController#clear` mewajibkan Admin | **FAIL** | `CRIT-01` | Tidak ada guard role Admin sebelum `ActivityStream.delete_all` |
| `TicketOpenCountController#clear_activity` mewajibkan Admin | **FAIL** | `CRIT-01` | Tidak ada guard role Admin sebelum `ActivityStream.delete_all` |
| `TicketRatingsController#show` memanggil `authorize!(ticket, :show?)` | **FAIL** | `HIGH-01` | Tidak ada verifikasi kepemilikan / otorisasi tiket |
| `TicketRatingsController#agent_summary` membatasi PII & detail tiket | **FAIL** | `HIGH-01` | Membocorkan `email`, `ticket_title`, `customer_name` tanpa cek admin/`is_self` |
| `TelegramRatingHandler#handle_callback` memverifikasi `chat_id` | **FAIL** | `HIGH-02` | Belum memverifikasi kecocokan `chat_id` terhadap tiket |
| `SlaReportsController#ticket_sla` memanggil `authorize!(ticket, :show?)` | **FAIL** | `HIGH-03` | Belum menerapkan group-level scoping Zammad |
| `AIChatController#admin_show` tidak mengembalikan plaintext `api_key` | **FAIL** | `HIGH-04` | Masih mengembalikan `api_key: raw_key` ke browser |

### Suite 4 — Input Escaping, Sanitization & File Upload Allowlist
| Test Case | Status | Keterangan |
| --- | :---: | --- |
| `sanitizeHtml` mempertahankan format aman & menghapus tag terlarang | **PASS** | `<b>test</b>` terjaga; `<form>`, `<iframe>`, `<object>`, `<embed>` dihapus; `< > &` di-escape |
| `validateAttachmentFile` mengizinkan ekstensi aman | **PASS** | `.pdf`, `.png`, `.txt` lolos validasi |
| `validateAttachmentFile` menolak ekstensi terlarang/ganda/kosong/>10MB | **PASS** | `.svg`, `.html`, `.exe`, `.php`, `.pdf.exe`, `.png.svg`, 0 byte, >10MB ditolak |
| `sanitizeFilename` membersihkan path separator | **PASS** | Karakter `/` dan `\` dibersihkan |
| Validasi kekuatan password (`isStrongPassword` & `profileUpdateSchema`) | **PASS** | Password lemah ditolak, password kuat diterima |
| `CustomProfileController` menolak `svg+xml` pada branding upload | **FAIL** | `SAFE_IMAGE_DATA_URL` masih mengizinkan `svg+xml` (`HIGH-05`) |
| `CustomProfileController#show_banner` memakai `Cache-Control: private` | **FAIL** | Masih memakai `Cache-Control: public, max-age=3600` tanpa sandbox CSP (`HIGH-05`) |

### Suite 5 — Rate Limiting Configuration
| Test Case | Status | Keterangan |
| --- | :---: | --- |
| `Zammad-Frontend/nginx.conf` memiliki `limit_req_zone` / `limit_req` | **FAIL** | Belum dikonfigurasi di Nginx |
| Overlay `Zammad-Backend/` memiliki `Rack::Attack` / throttle login | **FAIL** | Belum ada middleware throttle login di overlay backend |
| Live check HTTP `429` pada `/api/v1/signin` | **SKIPPED** | Opt-in: jalankan dengan `QA_ENABLE_RATE_LIMIT_TEST=true` |

### Suite 6 — Authenticated QA Integration Tests
Seluruh 5 test di suite ini berstatus **SKIPPED** karena kredensial akun test (`QA_CUSTOMER_EMAIL`, `QA_CUSTOMER_PASSWORD`, `QA_AGENT_EMAIL`, `QA_AGENT_PASSWORD`, dan `QA_OTHER_TICKET_ID`) belum diset:
- Logout menginvalidasi cookie sesi (`401` pada request berikutnya)
- Akun Customer ditolak (`403`) pada `/api/v1/permissions`, `/api/v1/sla_reports/summary`, `/api/v1/users_overview`
- Akun Customer ditolak (`403`/`404`) saat mengakses tiket milik akun lain
- Penolakan MIME banner tidak valid (`422`) pada `PUT /api/v1/profile`
- Login Agent berhasil dan dapat mengakses `/api/v1/sla_reports/summary`

---

## 3. Observasi Live Penting

1. **Temuan Baru — `OPTIONS` CORS Preflight Mengembalikan `Access-Control-Allow-Origin: *`**:
   Request `OPTIONS` dengan header `Origin: https://untrusted.example` dan `Access-Control-Request-Method: GET` ke `http://localhost:3000/api/v1/branding` maupun `/api/v1/signshow` mengembalikan:
   ```text
   access-control-allow-origin: *
   access-control-allow-methods: POST, GET, PUT, DELETE, PATCH, OPTIONS
   access-control-max-age: 1728000
   ```
   Header ini berasal dari penanganan preflight `OPTIONS` bawaan Zammad upstream di belakang proxy Nginx. Meskipun tidak menyertakan `Access-Control-Allow-Credentials: true`, sebaiknya `location ~ ^/(api|graphql|auth|ws|assets)` di `Zammad-Frontend/nginx.conf` tidak meneruskan/mengizinkan wildcard CORS untuk origin asing jika seluruh akses frontend bersifat same-origin.

2. **Duplikasi & Konflik Header Keamanan pada API Proxy**:
   Response API via `http://localhost:3000/api/v1/signshow` mengirim header ganda karena Nginx menambahkan `add_header` secara global pada block `server` di atas header dari Rails:
   - `content-security-policy`: Rails mengirim policy lengkap (`default-src 'self'; object-src 'none'; ...`), sedangkan Nginx menambahkan policy kedua yang hanya berisi `frame-ancestors 'self' moz-extension: chrome-extension:;`.
   - `x-xss-protection`: Rails mengirim `0`, sedangkan Nginx mengirim `1; mode=block`.

3. **Cookie Sesi**:
   `_zammad_session_a138cfd0f37` sudah menggunakan `path=/; httponly; samesite=lax`. Flag `Secure` belum aktif karena server berjalan di HTTP lokal (`http://localhost:3000`); pastikan diaktifkan ketika TLS/HTTPS dipasang di produksi.

---

## 4. Rekomendasi Perbaikan Prioritas

1. **P0 — Otorisasi & Data Exposure (Backend)**:
   - Tambahkan guard Admin pada `ActivityStreamController#clear` dan hapus/batasi `TicketOpenCountController#clear_activity` (`CRIT-01`).
   - Tambahkan `authorize!(ticket, :show?)` pada `TicketRatingsController#show` dan `SlaReportsController#ticket_sla` (`HIGH-01`, `HIGH-03`).
   - Batasi `email`, `ticket_id`, `ticket_number`, `ticket_title`, dan `customer_name` di `TicketRatingsController#agent_summary` hanya untuk Admin atau agent itu sendiri (`HIGH-01`).
   - Verifikasi `chat_id` & `participating_agents` pada `TelegramRatingHandler#handle_callback` (`HIGH-02`).
   - Hapus `api_key` plaintext dari response JSON `AIChatController` dan pastikan validasi SSRF diperbaiki sebelum modul AI Chat di-mount (`CRIT-02`, `HIGH-04`).
2. **P0 — Hardening Upload (`HIGH-05`)**:
   - Tolak `image/svg+xml` pada `SAFE_IMAGE_DATA_URL` dan ubah `show_banner` menjadi `Cache-Control: private` dengan `Content-Security-Policy: default-src 'none'; sandbox`.
3. **P1 — Nginx, Header & CORS**:
   - Tambahkan `server_tokens off;` dan `X-Frame-Options: SAMEORIGIN` pada `Zammad-Frontend/nginx.conf`.
   - Terapkan CSP lengkap pada lokasi HTML statis SPA, dan gunakan `proxy_hide_header` atau pindahkan `add_header` ke block `location` statis agar tidak menduplikasi/menimpa header CSP & `X-XSS-Protection` dari Rails.
   - Nonaktifkan/batasi header `Access-Control-Allow-Origin: *` pada preflight `OPTIONS` jika API hanya digunakan oleh frontend same-origin.
   - Tambahkan `limit_req_zone` + `limit_req` pada `/api/v1/signin` di `nginx.conf` (atau `Rack::Attack` di backend).
4. **P1 — HTTPS Produksi**:
   - Terminasi TLS di reverse proxy produksi, aktifkan `Strict-Transport-Security`, dan pastikan cookie sesi memakai flag `Secure`.

---

## 5. Cara Menjalankan Ulang (Termasuk Authenticated Tests)

Untuk menjalankan seluruh suite termasuk test terautentikasi (RBAC lintas akun, invalidasi logout, dan penolakan MIME invalid):

```bash
QA_FRONTEND_URL=http://localhost:3000 \
QA_BACKEND_URL=http://127.0.0.1:8000 \
QA_CUSTOMER_EMAIL="customer@example.com" \
QA_CUSTOMER_PASSWORD="PasswordTest!" \
QA_AGENT_EMAIL="agent@example.com" \
QA_AGENT_PASSWORD="PasswordTest!" \
QA_OTHER_TICKET_ID="1" \
node --test --test-reporter=spec tests/security-verification.test.mjs
```

*(Opsional)* Tambahkan `QA_ENABLE_RATE_LIMIT_TEST=true` bila ingin ikut menguji respons HTTP `429` pada `/api/v1/signin`.
