# 🗂️ Bedah Tuntas Struktur Proyek Brisk IT Helpdesk

Selamat datang di dokumentasi arsitektur **Brisk IT Helpdesk**! Dokumen ini ditulis supaya siapa pun yang baru bergabung—baik *frontend developer*, *backend developer*, maupun *sysadmin* di instansi atau perusahaan mana pun—bisa langsung paham cara kerja proyek ini dari hulu ke hilir tanpa perlu menebak-nebak isi foldernya.

---

## Daftar Isi

1. [Gambaran Besar: Analogi Dapur & Ruang Tamu](#1-gambaran-besar-analogi-dapur--ruang-tamu)
2. [Bagaimana Satu Klik Mengalir di Sistem Ini?](#2-bagaimana-satu-klik-mengalir-di-sistem-ini)
3. [Peta Folder Utama (Root Workspace)](#3-peta-folder-utama-root-workspace)
4. [Folder 1: `zammad-docker-compose/` (Mesin Asli)](#4-folder-1-zammad-docker-compose-mesin-asli)
5. [Folder 2: `Zammad-Backend/` (Bumbu & Fitur Tambahan Rails)](#5-folder-2-zammad-backend-bumbu--fitur-tambahan-rails)
6. [Folder 3: `Zammad-Frontend/` (Wajah Baru Berbasis Svelte 5)](#6-folder-3-zammad-frontend-wajah-baru-berbasis-svelte-5)
7. [Resep Praktis: Kalau Mau Menambah Fitur Baru, Mulai dari Mana?](#7-resep-praktis-kalau-mau-menambah-fitur-baru-mulai-dari-mana)
8. [Aturan Emas Agar Tetap Aman Saat Upgrade Zammad](#8-aturan-emas-agar-tetap-aman-saat-upgrade-zammad)

---

## 1. Gambaran Besar: Analogi Dapur & Ruang Tamu

Kalau kita membangun aplikasi *ticketing* tingkat instansi dari nol, kita harus mengurus ratusan detail rumit: antrean email masuk (IMAP/SMTP), manajemen hak akses (*role & permission*), lampiran file besar, pencatatan riwayat perubahan tiket, pencarian cepat ribuan pesan, hingga koneksi *webhook* Telegram. Untungnya, [**Zammad**](https://zammad.org/) sudah punya semua mesin itu dan sudah teruji bertahun-tahun.

Masalahnya hanya satu: tampilan bawaan Zammad dirancang dengan teknologi lama yang agak kaku kalau mau didesain ulang secara modern. Kalau kita memaksa mengobrak-abrik kode tampilan langsung di dalam Zammad, kita akan kesulitan setiap kali Zammad merilis versi atau tambalan keamanan (*security patch*) baru.

Karena itu, proyek ini memakai konsep **Headless Zammad**. Bayangkan sebuah restoran:

- **`zammad-docker-compose/` adalah dapur utamanya.** Semua kompor, kulkas (PostgreSQL), pelayan pesan-antar (Scheduler & WebSocket), dan mesin pencari bahan (Elasticsearch) berasal langsung dari pabrik resmi Zammad. Kita tidak membongkar dapurnya.
- **`Zammad-Backend/` adalah rak bumbu rahasia kita.** Saat instansi butuh menu tambahan yang belum ada di Zammad standar—seperti laporan analitik SLA khusus, sistem rating bintang per petugas lewat Web & Bot Telegram, atau kunci anti-login ganda—kita menyelipkan modul Ruby kecil secara rapi ke dapur lewat fitur *volume mount* Docker.
- **`Zammad-Frontend/` adalah ruang tamu barunya (Brisk).** Pengunjung, pelapor tiket, petugas *support*, dan admin tidak lagi masuk ke dapur Zammad yang rumit, melainkan duduk di ruang tamu modern berbasis **Svelte 5** dan **Tailwind CSS v4** yang jauh lebih cepat, bersih, dan nyaman dibuka dari laptop maupun HP.

---

## 2. Bagaimana Satu Klik Mengalir di Sistem Ini?

Mungkin sempat muncul pertanyaan: *"Kalau ada folder Zammad dan folder Svelte, berarti kita menjalankan dua aplikasi di dua port berbeda dong?"*

Jawabannya: **Tidak untuk pengguna.** Semuanya disatukan di balik **satu pintu masuk (single entrypoint)** oleh Nginx di dalam container `zammad-frontend`.

```mermaid
sequenceDiagram
    participant U as Browser Pengguna (Desktop/HP)
    participant FE as zammad-frontend (Nginx Port 3000/80)
    participant ZN as zammad-nginx (Internal 8080)
    participant RB as zammad-railsserver (+ Zammad-Backend)

    U->>FE: Buka halaman /tickets atau /mobile
    FE-->>U: Kirim file statis SvelteKit (HTML/CSS/JS)
    U->>FE: Request data /api/v1/tickets (beserta Cookie & CSRF)
    FE->>ZN: Teruskan otomatis (Reverse Proxy)
    ZN->>RB: Proses di Rails + Modul Kustom kita
    RB-->>U: Kembalikan JSON data tiket
```

Begitu seseorang membuka aplikasi ini di browser:
1. Jika alamat yang diminta adalah halaman antarmuka (seperti `/`, `/login`, `/tickets/12`, `/sla-reports`, atau `/mobile`), Nginx langsung menyajikan aplikasi **SvelteKit** dalam hitungan milidetik.
2. Jika aplikasi SvelteKit membutuhkan data dari server (semua URL yang diawali `/api`, `/ws`, `/graphql`, `/auth`, atau `/assets`), Nginx di pintu yang sama langsung meneruskannya di belakang layar ke `zammad-nginx` di jaringan internal Docker.
3. Karena tampilan dan API keluar-masuk lewat **satu pintu (satu domain & satu port)** yang sama, browser tidak mengalami masalah *CORS*, dan *session cookie* bawaan Zammad bekerja mulus tanpa trik aneh-aneh.

Lalu bagaimana dengan `zammad-nginx`? Port bawaannya kita kunci hanya ke `127.0.0.1:8000` menggunakan fitur `!override` Docker Compose. Artinya: orang luar **tidak bisa** mengakses tampilan lama Zammad, tetapi *developer* di komputer lokal tetap bisa memakainya untuk *hot-reload* Vite (`make dev-fe`), dan admin server tetap punya "pintu darurat" lewat SSH tunnel bila sewaktu-waktu diperlukan.

---

## 3. Peta Folder Utama (Root Workspace)

Saat kamu membuka folder induk proyek ini, kamu akan menemukan susunan berikut:

```text
Zammad/
├── .agent/
│   └── project-overview.md       # Catatan konteks kilat khusus untuk AI Coding Agent
├── docs/
│   ├── assets/                   # Logo & ilustrasi SVG untuk dokumentasi
│   ├── PANDUAN_INSTALASI.md      # Panduan pasang di server dari nol sampai siap pakai
│   └── STRUKTUR_PROYEK.md        # Dokumen yang sedang kamu baca ini
├── Makefile                      # "Remot kontrol" proyek: semua perintah harian berkumpul di sini
├── docker-compose.override.yml   # Jembatan yang menyambungkan Backend & Frontend ke Zammad resmi
├── .env.example                  # Contoh pengaturan port & zona waktu
├── .gitignore                    # Daftar file sementara yang tidak perlu masuk ke Git
├── README.md                     # Halaman profil utama repositori GitHub
├── zammad-docker-compose/        # Folder 1: Mesin resmi Zammad (murni upstream)
├── Zammad-Backend/               # Folder 2: Kode tambahan Ruby on Rails
└── Zammad-Frontend/              # Folder 3: Kode tampilan baru Svelte 5 + Tailwind 4
```

### Peran File Penting di Root
- **`Makefile`**: Daripada menghafal perintah `docker compose --project-directory ...` yang panjang, cukup ketik `make up`, `make build-fe`, `make restart-be`, atau `make migrate`. Ketik `make help` kapan saja untuk melihat contekan perintahnya.
- **`docker-compose.override.yml`**: Semua jalur (*path*) di dalamnya ditulis relatif (`../Zammad-Backend/...` dan `../Zammad-Frontend`). Berkat ini, proyek bersifat **100% portabel**—mau ditaruh di `/home/budi/Zammad`, `/opt/helpdesk`, atau `/srv/ticketing`, semuanya langsung jalan tanpa perlu mengubah satu baris kode pun. Karena folder `zammad-docker-compose` secara bawaan mengabaikan file *override* di `.gitignore`-nya, kita menyimpan salinan utamanya di *root*, lalu `Makefile` otomatis menyalinnya setiap kali kamu menjalankan perintah.

---

## 4. Folder 1: `zammad-docker-compose/` (Mesin Asli)

Folder ini adalah hasil *clone* murni dari repositori resmi [`github.com/zammad/zammad-docker-compose`](https://github.com/zammad/zammad-docker-compose).

Di dalam `docker-compose.yml` resminya, Zammad menyalakan beberapa container yang saling bekerja sama:
- **`zammad-postgresql`**: Database utama tempat seluruh tiket, akun pengguna, grup, hingga rating disimpan.
- **`zammad-redis` & `zammad-memcached`**: Penyimpanan memori cepat untuk sesi *login*, *cache*, dan komunikasi *real-time* WebSocket.
- **`zammad-elasticsearch`**: Mesin pencari super cepat agar ribuan isi percakapan tiket bisa dicari dalam sekejap.
- **`zammad-init`**: Pekerja pembuka yang hanya jalan sebentar saat pertama kali menyala untuk menyiapkan isi awal database.
- **`zammad-railsserver`**: Otak utama aplikasi berbasis Ruby on Rails yang melayani seluruh permintaan API.
- **`zammad-scheduler`**: Pekerja latar belakang yang mengurus pengiriman email, jadwal otomatis (*trigger*), penarikan pesan, dan tugas rutin lainnya.
- **`zammad-websocket`**: Jalur komunikasi dua arah untuk pembaruan langsung.
- **`zammad-backup`**: Layanan pencadangan otomatis harian bawaan Zammad.

> **Prinsip penting:** Jangan pernah mengedit `zammad-docker-compose/docker-compose.yml` secara langsung. Kalau ingin menambah *environment variable*, taruh di `zammad-docker-compose/.env`. Kalau ingin mengubah perilaku container atau menambah *volume*, lakukan di `docker-compose.override.yml`.

---

## 5. Folder 2: `Zammad-Backend/` (Bumbu & Fitur Tambahan Rails)

Di sinilah kita menambahkan kemampuan baru ke dalam Zammad.

Satu keputusan desain yang sangat krusial di folder ini adalah **Selective Per-File Bind Mount**. Kita **tidak** me-*mount* satu folder `app/controllers/` secara utuh ke dalam container (karena kalau begitu, ratusan controller asli Zammad di dalam container akan tertimpa hilang!). Sebaliknya, kita hanya me-*mount* **satu per satu file kustom** yang kita butuhkan.

Berikut peta lengkap isi `Zammad-Backend/` dan tugas masing-masing file:

```text
Zammad-Backend/
├── AGENTS.md
├── README.md
├── app/
│   ├── controllers/
│   │   ├── activity_stream_controller.rb
│   │   ├── channels_telegram_controller.rb
│   │   ├── custom_profile_controller.rb
│   │   ├── permissions_controller.rb
│   │   ├── sla_reports_controller.rb
│   │   ├── ticket_open_count_controller.rb
│   │   └── ticket_ratings_controller.rb
│   ├── models/
│   │   ├── ticket_rating.rb
│   │   └── ticket/
│   │       ├── sets_close_time.rb
│   │       └── triggers_rating.rb
│   └── policies/controllers/
│       ├── permissions_controller_policy.rb
│       ├── sla_reports_controller_policy.rb
│       ├── ticket_open_count_controller_policy.rb
│       └── ticket_ratings_controller_policy.rb
├── config/
│   ├── initializers/
│   │   └── brisk_hooks.rb
│   └── routes/
│       ├── custom_profile.rb
│       ├── permissions.rb
│       ├── sla_reports.rb
│       ├── ticket_open_count.rb
│       └── ticket_ratings.rb
├── db/migrate/
│   └── 20261019100000_create_ticket_ratings.rb
└── lib/
    ├── rack/middleware/
    │   └── secure_context.rb
    ├── single_session_enforcement.rb
    ├── stats/
    │   ├── ticket_escalation.rb
    │   ├── ticket_in_process.rb
    │   ├── ticket_load_measure.rb
    │   └── ticket_reopen.rb
    └── telegram_rating_handler.rb
```

### Penjelasan Bagian demi Bagian

#### A. Pengait Otomatis (`config/initializers/brisk_hooks.rb`)
Daripada menimpa file inti Zammad seperti `app/models/ticket.rb` atau `app/models/user.rb` (yang hampir pasti berubah setiap Zammad rilis versi baru), file mungil ini berjalan otomatis saat Rails menyala untuk "menempelkan" fitur tambahan kita dari luar:
- Menempelkan *concern* pencatat waktu tutup (`Ticket::SetsCloseTime`) dan pemicu rating (`Ticket::TriggersRating`) ke model `Ticket`.
- Menambahkan relasi `ratings` pada `Ticket` serta `received_ratings` & `given_ratings` pada `User`.
- Memasang penjaga sesi tunggal (`SingleSessionEnforcement`) di depan `SessionsController` bawaan Zammad.

#### B. Controller API (`app/controllers/`) & Routing (`config/routes/`)
Zammad secara otomatis membaca semua file di dalam `config/routes/*.rb`, sehingga kita cukup membuat file *route* terpisah untuk mendaftarkan *endpoint* baru:
1. **`sla_reports_controller.rb`** (`config/routes/sla_reports.rb`)
   Melayani seluruh kebutuhan halaman Laporan SLA dan kartu SLA di detail tiket:
   - `GET /api/v1/sla_reports/summary`: Total tiket selesai, rata-rata waktu penyelesaian, waktu tercepat & terlama, jumlah tiket di bawah 1 jam & 24 jam, serta persentase kepatuhan SLA.
   - `GET /api/v1/sla_reports/chart_data`: Data grafik tren penyelesaian harian, pengelompokan durasi (`< 1 Jam` s/d `> 3 Hari`), serta perbandingan per grup dan prioritas.
   - `GET /api/v1/sla_reports/tickets`: Tabel rincian tiket selesai lengkap dengan paginasi dan filter pencarian/tanggal/grup/prioritas.
   - `GET /api/v1/sla_reports/filters_meta`: Daftar grup dan prioritas aktif untuk pilihan filter.
   - `GET /api/v1/sla_reports/ticket_sla/:id`: Menghitung waktu berjalan (*elapsed time*) atau waktu selesai sebuah tiket secara akurat untuk komponen timer SLA di halaman detail tiket (khusus petugas/admin).
2. **`ticket_ratings_controller.rb`** (`config/routes/ticket_ratings.rb`)
   Mengurus sistem penilaian kepuasan pelayanan:
   - `GET /api/v1/ticket_ratings/:ticket_id`: Mengecek apakah tiket sudah ditutup, siapa saja petugas yang ikut membalas tiket tersebut, dan apakah pemilik tiket berhak memberi penilaian.
   - `POST /api/v1/ticket_ratings`: Menyimpan rating bintang (1–5) dan ulasan teks untuk masing-masing petugas yang membantu di tiket tersebut (terkunci sekali kirim agar adil).
   - `GET /api/v1/agent_rating/:user_id`: Menyajikan profil performa seorang petugas (rata-rata bintang, sebaran bintang 1 sampai 5, dan 50 ulasan terbaru).
3. **`ticket_open_count_controller.rb`** (`config/routes/ticket_open_count.rb`)
   - `GET /api/v1/ticket_open_count`: Mengambil angka *real-time* langsung dari database untuk kartu-kartu di Dashboard (jumlah tiket *open*, total seluruh tiket, rating petugas yang sedang login, serta rekor penyelesaian tercepat/terlama).
4. **`custom_profile_controller.rb`** (`config/routes/custom_profile.rb`)
   - `PUT /api/v1/profile`: Memudahkan setiap pengguna mengubah nama, email, nomor telepon, departemen, dan kata sandi mereka sendiri.
   - `GET /api/v1/user_hover_card/:id`: Menyediakan data kartu profil mini saat kursor diarahkan ke avatar seseorang (menampilkan rating jika ia petugas, atau riwayat singkat tiketnya jika dilihat oleh Admin).
   - `GET /api/v1/ticket_users/:ticket_id`: Mengambil informasi nama, peran, dan foto profil semua orang yang terlibat di satu tiket agar percakapan tiket tampil lengkap walaupun dibuka oleh pelanggan biasa (yang secara standar tidak punya akses ke daftar seluruh user Zammad).
   - `DELETE /api/v1/admin/users/:id`: Memungkinkan Administrator menghapus akun pengguna secara bersih dari panel pengaturan (dengan perlindungan agar akun sistem ID 1 dan akun diri sendiri tidak terhapus).
5. **`permissions_controller.rb`** (`config/routes/permissions.rb`)
   - `GET /api/v1/permissions`: Mengirim daftar seluruh *permission* aktif di Zammad untuk ditampilkan saat Admin mengatur *Roles*.
6. **`activity_stream_controller.rb`** *(Override file bawaan Zammad)*
   - Mempertahankan fungsi asli `GET /api/v1/activity_stream` dan menambahkan aksi `clear` (`POST /api/v1/activity_stream/clear`) agar Admin bisa membersihkan riwayat aktivitas dashboard bila sudah terlalu penuh.
7. **`channels_telegram_controller.rb`** *(Override file bawaan Zammad)*
   - Menambahkan pencegat (*interceptor*) pada `webhook` Telegram: ketika pelanggan menekan tombol bintang (`rate:...`) atau membalas komentar penilaian di Telegram, pesan tersebut ditangani oleh `TelegramRatingHandler` dan **tidak** dianggap sebagai pembukaan tiket baru.

#### C. Model, Migrasi & Kebijakan Akses (`app/models/`, `db/migrate/`, `app/policies/`)
- **`db/migrate/20261019100000_create_ticket_ratings.rb`**: Membuat tabel `ticket_ratings` sekaligus menambahkan kolom `average_rating` dan `total_ratings` di tabel `users` supaya pembacaan nilai rata-rata petugas tetap instan tanpa membebani database.
- **`app/models/ticket_rating.rb`**: Menentukan siapa saja petugas yang berpartisipasi di sebuah tiket (berdasarkan siapa yang mengirim balasan/artikel selain pelanggan), serta memperbarui rata-rata bintang petugas setiap kali ada ulasan masuk.
- **`app/models/ticket/sets_close_time.rb`**: Memastikan setiap tiket yang berpindah ke status `closed` langsung memiliki catatan `close_at`, `last_close_at`, `close_in_min` (durasi penyelesaian dalam menit), dan `first_response_in_min`, lalu menyegarkan statistik dashboard di latar belakang.
- **`app/models/ticket/triggers_rating.rb`**: Mendeteksi momen ketika tiket baru saja ditutup; jika tiket tersebut berasal dari Telegram, ia otomatis memanggil `TelegramRatingHandler`.
- **`app/policies/controllers/*`**: Paturan izin Pundit bawaan Zammad untuk memastikan setiap controller baru hanya bisa diakses oleh pengguna yang sudah terautentikasi sesuai perannya.

#### D. Keamanan, Sesi, Statistik & Bot Telegram (`lib/`)
- **`lib/telegram_rating_handler.rb`**: Mengatur percakapan interaktif di Bot Telegram saat tiket selesai—mengirim tombol pilihan bintang 1–5 untuk setiap petugas, menunggu pelanggan mengetik pesan kesan/komentar (atau menekan tombol *Lewati*), lalu menyimpannya ke `ticket_ratings`.
- **`lib/single_session_enforcement.rb`**: Mencegah satu akun dipakai masuk bersamaan di dua tempat. Jika masih ada sesi persisten yang aktif dalam 12 jam terakhir, percobaan login baru akan ditolak dengan pesan ramah berbahasa Indonesia sampai sesi sebelumnya keluar (*logout*). Saat *logout*, seluruh sesi persisten milik user tersebut ikut dibersihkan.
- **`lib/rack/middleware/secure_context.rb`** *(Override middleware bawaan Zammad)*: Berdiri paling depan sebelum *request* menyentuh Rails. Tugasnya memeriksa URL dan parameter dari pola serangan umum (SQL Injection, XSS di URL, Path Traversal `../`, dan Null-Byte Injection), menolak permintaan mencurigakan dengan status `403 Forbidden`, mencatatnya di log, dan menambahkan *HTTP Security Headers*.
- **`lib/stats/ticket_*.rb`**: Menyesuaikan modul statistik internal Zammad agar selaras dengan metrik *real-time* dan data rating petugas.

---

## 6. Folder 3: `Zammad-Frontend/` (Wajah Baru Berbasis Svelte 5)

Seluruh tampilan pengguna yang dinamai **Brisk** tinggal di folder ini. Aplikasi dibangun menggunakan **Svelte 5** dengan sintaks reaktif modern (**Runes**: `$state`, `$derived`, `$effect`, `$props`), **SvelteKit 3** dengan `@sveltejs/adapter-static` (menghasilkan SPA murni yang ringan), dan **Tailwind CSS v4**.

```text
Zammad-Frontend/
├── Dockerfile                    # Resep build 2-tahap (Node 24 build -> Nginx Alpine serve)
├── nginx.conf                    # Konfigurasi server statis + reverse proxy ke Zammad internal
├── vite.config.ts                # Pengaturan bundler Vite + proxy dev lokal ke 127.0.0.1:8000
├── package.json                  # Daftar pustaka frontend & skrip npm
└── src/
    ├── app.html                  # Kerangka dasar dokumen HTML
    ├── hooks.server.ts           # Hook header keamanan saat mode server/dev SvelteKit
    ├── lib/
    │   ├── api/
    │   │   └── client.ts         # Jantung komunikasi HTTP ke Zammad + pengelola CSRF otomatis
    │   ├── components/
    │   │   ├── UserAvatarHoverCard.svelte
    │   │   ├── brand/            # Logo Brisk & lencana "Powered by Zammad"
    │   │   ├── layout/           # Kerangka utama AppShell (Sidebar + Topbar) & Toaster Notifikasi
    │   │   └── ui/               # Komponen dasar (Button, Card, Badge, Input, Label, Skeleton, dll.)
    │   ├── config/
    │   │   └── settings-menu.ts  # Daftar kategori & menu halaman Pengaturan Admin
    │   ├── schemas/
    │   │   └── security.ts       # Skema validasi input berbasis Zod
    │   ├── stores/
    │   │   ├── auth.svelte.ts          # Penyimpan sesi user yang sedang login & pendeteksi role
    │   │   └── notifications.svelte.ts # Pemantau tiket baru/balasan + bunyi notifikasi Web Audio
    │   ├── types/
    │   │   └── zammad.ts         # Definisi tipe data TypeScript untuk objek-objek Zammad
    │   └── utils/
    │       ├── attachments.ts    # Pembantu konversi & format ukuran file lampiran
    │       ├── mobile.ts         # Pendeteksi layar smartphone & pengingat pilihan "Mode Desktop"
    │       └── sanitize.ts       # Pembersih HTML artikel tiket (DOMPurify) agar aman dari XSS
    └── routes/
        ├── layout.css            # Tema warna hangat Brisk (#FAF9F6 & aksen #FF3E00) + animasi
        ├── +layout.svelte        # Penjaga gerbang login & pengarah otomatis Desktop <-> Mobile
        ├── +page.svelte          # Halaman Dashboard utama
        ├── login/                # Halaman masuk (Login)
        ├── profile/              # Halaman pengaturan profil pribadi
        ├── ratings/              # Halaman daftar & ringkasan penilaian petugas
        ├── sla-reports/          # Halaman analitik & laporan kepatuhan SLA
        ├── tickets/              # Daftar tiket, form buat tiket baru (/new), & ruang obrolan (/[id])
        ├── settings/             # Panel Admin (Users, Groups, Roles, Orgs, SLAs, Email, Telegram, + [section])
        └── mobile/               # Versi khusus layar ponsel (/mobile, /new, /tickets/[id], /profile)
```

### Hal-Hal Menarik di Dalam `Zammad-Frontend`

1. **Pengelola CSRF Tanpa Pusing (`src/lib/api/client.ts`)**
   Rails di Zammad mewajibkan header `X-CSRF-Token` untuk setiap aksi perubahan data (`POST`, `PUT`, `PATCH`, `DELETE`). File `client.ts` mengurusnya secara transparan: sebelum mengirim perubahan pertama, ia mengambil token dari `/api/v1/signshow`, menyimpannya di memori, dan kalau tokennya kedaluwarsa di tengah jalan, ia otomatis mengambil ulang lalu mengulangi permintaan tanpa mengganggu pengguna.
2. **Deteksi Peran Pintar (`src/lib/stores/auth.svelte.ts`)**
   Begitu pengguna berhasil masuk, `auth` langsung memetakan apakah ia seorang `admin`, `agent` (petugas), atau `customer` (pelapor). Seluruh menu di *sidebar*, tombol aksi tiket, hingga halaman pengaturan otomatis menyesuaikan diri berdasarkan peran ini.
3. **Pengalaman Khusus Ponsel (`src/routes/mobile/*` & `src/lib/utils/mobile.ts`)**
   Daripada hanya mengecilkan tabel desktop yang padat ke layar HP, proyek ini menyediakan jalur `/mobile` tersendiri dengan navigasi jempol di bagian bawah layar (*bottom bar*). Saat pengguna membuka aplikasi dari HP, `+layout.svelte` otomatis mengarahkannya ke `/mobile`. Kalau ia butuh fitur lengkap desktop dari HP, tersedia tombol **"Desktop"** di pojok kanan atas untuk berpindah kapan saja.
4. **Satu Halaman Dinamis untuk Puluhan Pengaturan Zammad (`src/routes/settings/[section]/+page.svelte`)**
   Menu yang paling sering dipakai Admin—seperti **Users, Groups, Roles, Organizations, SLAs, Email, dan Telegram**—dibuatkan halaman khusus dengan antarmuka yang sangat terpoles. Sementara puluhan menu Zammad lainnya (seperti *Triggers, Macros, Overviews, Tags, Webhooks, System Settings, Security, AI, Audit Logs*, hingga *Monitoring*) ditangani secara cerdas oleh satu halaman dinamis `[section]/+page.svelte` yang bisa menampilkan tabel CRUD, formulir *settings* per kategori, maupun informasi sistem (*key-value*).
5. **Notifikasi Berbunyi Tanpa File MP3 Eksternal (`src/lib/stores/notifications.svelte.ts`)**
   Setiap 10 detik aplikasi memeriksa pembaruan tiket terbaru. Bila ada tiket masuk atau balasan baru dari lawan bicara, muncul *toast* di layar diiringi denting dua nada lembut (`E5 → A5`) yang dibangkitkan langsung lewat **Web Audio API** bawaan browser—ringan dan bisa dibisukan lewat ikon speaker di pojok kanan atas.

---

## 7. Resep Praktis: Kalau Mau Menambah Fitur Baru, Mulai dari Mana?

### Skenario A: Hanya Menambah / Mengubah Tampilan di Frontend
1. Nyalakan stack Docker seperti biasa (`make up`), lalu jalankan `make dev-fe` agar perubahan terlihat seketika (*hot-reload*).
2. Buat atau ubah komponen/halaman di `Zammad-Frontend/src/routes/...` menggunakan `api.get` / `api.post` dari `#lib/api/client.js`.
3. Jika sudah puas, cek kerapian kode dengan `make check-fe`, lalu perbarui container produksi dengan `make build-fe`.

### Skenario B: Menambah Endpoint API Baru di Backend
1. Buat controller baru di `Zammad-Backend/app/controllers/nama_fitur_controller.rb`.
2. Daftarkan alamat URL-nya di `Zammad-Backend/config/routes/nama_fitur.rb`.
3. (Jika memakai `authenticate_and_authorize!`) tambahkan file izin di `Zammad-Backend/app/policies/controllers/nama_fitur_controller_policy.rb`.
4. **Jangan lupa!** Daftarkan ketiga path file baru tersebut di bagian `x-custom-backend -> volumes` pada `docker-compose.override.yml` di folder utama agar ikut masuk ke dalam container.
5. Jalankan `make up` (atau `make restart-be` jika file sudah terdaftar sebelumnya).

---

## 8. Aturan Emas Agar Tetap Aman Saat Upgrade Zammad

Agar sistem ini tetap awet bertahun-tahun untuk instansi mana pun:
1. **Biarkan `zammad-docker-compose/docker-compose.yml` tetap perawan.** Semua penyesuaian container wajib lewat `docker-compose.override.yml` dan `.env`.
2. **Hindari menimpa model inti Zammad (`ticket.rb`, `user.rb`).** Gunakan pola suntik (*concern* / `prepend`) di `Zammad-Backend/config/initializers/brisk_hooks.rb`.
3. **Kenali 7 file yang menimpa bawaan Zammad.** Dari 28 file di `Zammad-Backend`, 21 file adalah file murni baru yang hampir mustahil bentrok saat Zammad *upgrade*. Hanya 7 file berikut yang menimpa file asli Zammad dan perlu dilirik sekilas ketika menaikkan versi Zammad mayor:
   - `app/controllers/activity_stream_controller.rb`
   - `app/controllers/channels_telegram_controller.rb`
   - `lib/rack/middleware/secure_context.rb`
   - `lib/stats/ticket_escalation.rb`
   - `lib/stats/ticket_in_process.rb`
   - `lib/stats/ticket_load_measure.rb`
   - `lib/stats/ticket_reopen.rb`
4. **Masalah pengiriman email diselesaikan di Pengaturan Admin, bukan di kode.** Jangan mengubah kode backend untuk menyembunyikan *error* pengiriman email atau melewati verifikasi; cukup sesuaikan konfigurasi SMTP/IMAP melalui menu **Pengaturan → Email** di antarmuka aplikasi.
