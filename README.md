<div align="center">

<img src="docs/assets/hero-banner.svg" alt="Brisk IT Helpdesk — Powered by Zammad" width="100%" />

<br />
<br />

[![Zammad Engine](https://img.shields.io/badge/Zammad-v7.2+-F59E0B?style=for-the-badge&logo=zammad&logoColor=white)](https://zammad.org/)
[![Svelte 5](https://img.shields.io/badge/Svelte_5-Runes-FF3E00?style=for-the-badge&logo=svelte&logoColor=white)](https://svelte.dev/)
[![Tailwind CSS v4](https://img.shields.io/badge/Tailwind_CSS-v4-06B6D4?style=for-the-badge&logo=tailwindcss&logoColor=white)](https://tailwindcss.com/)
[![Ruby on Rails](https://img.shields.io/badge/Rails_Overlay-Custom_API-CC0000?style=for-the-badge&logo=rubyonrails&logoColor=white)](./Zammad-Backend)
[![Docker Compose](https://img.shields.io/badge/Docker-Single_Port-2496ED?style=for-the-badge&logo=docker&logoColor=white)](./docker-compose.override.yml)

<p align="center">
  <strong>Sistem Ticketing & IT Service Desk siap pakai untuk instansi pemerintah, kampus, rumah sakit, maupun perusahaan.</strong><br />
  Menggabungkan ketangguhan mesin backend <b>Zammad</b> dengan antarmuka baru yang ringan, responsif, dan ramah pengguna.
</p>

<p align="center">
  <a href="#-kenapa-proyek-ini-dibuat">Kenapa Brisk?</a> •
  <a href="#-fitur-unggulan">Fitur Unggulan</a> •
  <a href="#-arsitektur-satu-pintu">Arsitektur</a> •
  <a href="#-mulai-cepat-quick-start">Quick Start</a> •
  <a href="docs/STRUKTUR_PROYEK.md">Struktur Proyek</a> •
  <a href="docs/PANDUAN_INSTALASI.md">Panduan Instalasi</a>
</p>

</div>

---

## 💡 Kenapa Proyek Ini Dibuat?

<img align="right" src="docs/assets/zammad-logo.svg" alt="Zammad Core Engine" width="175" />

[**Zammad**](https://zammad.org/) adalah salah satu platform *open-source helpdesk* terbaik di dunia—manajemen tiket, hak akses, pemicu (*trigger*), integrasi email, hingga bot Telegram-nya sudah sangat matang. Namun, antarmuka bawaannya cukup kompleks bagi pengguna awam dan sulit dirombak total tanpa merusak jalur *update* resminya.

**Brisk** menyelesaikan masalah tersebut dengan pendekatan **Headless Zammad**:
- **Mesin asli Zammad tidak dirusak**: Folder `zammad-docker-compose` tetap murni dari *upstream* resmi sehingga pembaruan versi dan *security patch* Zammad tetap mulus.
- **Antarmuka 100% baru**: Dibangun ulang menggunakan **Svelte 5 (Runes)**, **SvelteKit**, dan **Tailwind CSS v4**—termasuk tampilan khusus *smartphone* (`/mobile`) yang otomatis menyesuaikan perangkat.
- **Fitur ekstra siap pakai**: Laporan analitik SLA, pelacak durasi tiket *real-time*, penilaian kepuasan petugas via Web & Bot Telegram, hingga proteksi keamanan berlapis yang disuntikkan secara bersih lewat `Zammad-Backend`.
- **Satu pintu, 100% portabel**: Seluruh layanan berjalan di balik satu *port* publik tanpa *path hardcoded*, siap dipasang di server mana pun.

---

## ✨ Fitur Unggulan

| Area | Apa Saja yang Tersedia? |
| :--- | :--- |
| 🖥️ **UI Desktop & Mobile Modern** | Tampilan bersih dengan *collapsible sidebar*, transisi halus, serta mode khusus ponsel (`/mobile`) lengkap dengan navigasi bawah dan opsi pindah ke mode Desktop. |
| ⏱️ **Laporan & Live SLA Tracker** | Ringkasan kepatuhan SLA, rata-rata waktu penyelesaian, durasi tercepat & terlama, grafik tren harian, distribusi beban per grup/prioritas, serta penghitung durasi *live* di tiap tiket. |
| ⭐ **Rating Petugas (Web & Telegram)** | Pelanggan bisa memberi bintang 1–5 dan ulasan setelah tiket ditutup—baik langsung dari halaman web maupun otomatis lewat tombol interaktif di **Bot Telegram**. |
| 🔔 **Notifikasi Suara Real-Time** | Pemantauan tiket baru, balasan petugas/pelanggan, dan penutupan tiket lengkap dengan *toast notification* serta suara *chime* yang bisa dinyalakan/dimatikan. |
| 🛡️ **Keamanan & Single-Session** | **Security Shield Middleware** untuk menangkal SQL Injection, XSS, & Path Traversal di level *request*, ditambah **Single-Session Enforcement** agar satu akun tidak dipakai login ganda. |
| ⚙️ **Panel Admin Lengkap** | Pengelolaan Users, Groups, Roles, Organizations, SLAs, Email, Telegram Bot, hingga puluhan pengaturan sistem Zammad langsung dari antarmuka Brisk. |

---

## 🏗️ Arsitektur Satu Pintu

Meskipun terdiri dari tiga komponen (`zammad-docker-compose`, `Zammad-Backend`, dan `Zammad-Frontend`), pengguna akhir hanya mengakses **satu alamat dan satu port**:

```mermaid
flowchart TD
    User["🌐 Pengguna (Browser Desktop / Smartphone)"]
    FE["⚡ zammad-frontend (Nginx + SvelteKit SPA)<br/>Port Publik Tunggal: FRONTEND_PORT (default 3000)"]
    ZN["🔒 zammad-nginx (Internal / Localhost 127.0.0.1:8000)"]
    Rails["💎 zammad-railsserver + Zammad-Backend Overlay"]
    WS["🔌 zammad-websocket + Zammad-scheduler"]
    DB[("🐘 PostgreSQL 17 • Redis • Memcached • Elasticsearch")]

    User -->|"HTTP / WebSocket"| FE
    FE -->|"/ , /tickets , /mobile ..."| FE
    FE -->|"/api , /ws , /graphql , /auth , /assets"| ZN
    ZN --> Rails
    ZN --> WS
    Rails --> DB
    WS --> DB
```

---

## 📂 Peta Singkat Direktori

```text
Zammad/
├── .agent/                       # Panduan konteks cepat khusus untuk AI Coding Agent
├── docs/                         # Dokumentasi lengkap (Struktur Proyek & Panduan Instalasi)
├── Makefile                      # Pusat perintah harian (make up, make dev-fe, make migrate, dll.)
├── docker-compose.override.yml   # Konfigurasi overlay backend & single-port (relative path)
├── .env.example                  # Contoh pengaturan port & zona waktu
├── zammad-docker-compose/        # Stack Docker resmi Zammad (murni upstream, jangan diedit)
├── Zammad-Backend/               # Modul tambahan Ruby on Rails (SLA, Rating, Security, Hooks)
└── Zammad-Frontend/              # Aplikasi UI Brisk (Svelte 5, Tailwind CSS v4, Dockerfile)
```

> 📖 Ingin tahu fungsi setiap folder dan file secara mendalam dengan penjelasan yang santai? Baca **[Dokumentasi Struktur Proyek](docs/STRUKTUR_PROYEK.md)**.

---

## 🚀 Mulai Cepat (Quick Start)

Tidak perlu menginstal Ruby atau Node.js di server—cukup **Docker**, **Docker Compose**, **Git**, dan **Make**.

```bash
# 1. Clone repositori ini
git clone https://github.com/RakaYogaswaraPH/Ticket-In.git
cd Ticket-In

# 2. Unduh stack Docker resmi Zammad + siapkan file .env & override otomatis
make setup

# 3. Build frontend & jalankan seluruh layanan
make up

# 4. Jalankan migrasi tabel tambahan (rating agen) setelah container railsserver berstatus healthy
make migrate
```

Buka browser dan kunjungi **`http://localhost:3000`** (atau sesuai `FRONTEND_PORT` yang diatur di `zammad-docker-compose/.env`).

---

## 🛠️ Perintah Harian (`Makefile`)

Seluruh operasional cukup dijalankan dari folder utama proyek:

| Perintah | Kegunaan |
| :--- | :--- |
| `make setup` | Mengunduh `zammad-docker-compose` resmi (bila belum ada) + menyiapkan `.env` & override |
| `make up` | Menyalakan seluruh stack + membangun container frontend otomatis |
| `make down` | Mematikan seluruh container |
| `make ps` | Melihat status kesehatan seluruh container |
| `make dev-fe` | Menjalankan Vite *hot-reload* untuk mengedit UI Svelte secara lokal |
| `make check-fe` | Mengecek tipe TypeScript & diagnostik Svelte (`svelte-check`) |
| `make build-fe` | Membangun ulang container `zammad-frontend` setelah selesai mengedit UI |
| `make restart-be` | Me-restart `railsserver`, `scheduler`, & `websocket` seusai mengubah kode Ruby |
| `make migrate` | Menjalankan migrasi database Rails (`db:migrate`) |
| `make searchindex` | Membangun ulang indeks pencarian Elasticsearch |
| `make logs` | Memantau log seluruh layanan secara langsung (`make logs-be` / `make logs-fe`) |

---

## 📚 Dokumentasi Lengkap

- 📘 **[Panduan Instalasi & Deployment Server](docs/PANDUAN_INSTALASI.md)** — Langkah demi langkah instalasi dari nol di server Linux, pengaturan domain/SSL, backup-restore data, hingga pembaruan versi Zammad.
- 🗂️ **[Penjelasan Struktur Proyek](docs/STRUKTUR_PROYEK.md)** — Bedah tuntas cara kerja 3 folder, alur *overlay* backend, struktur halaman SvelteKit, dan panduan modifikasi untuk pengembang baru.
- 🤖 **[AI Agent Project Overview](.agent/project-overview.md)** — Ringkasan teknis terstruktur agar AI Assistant / Coding Agent langsung paham konteks dan aturan proyek ini.

---

<div align="center">
  <sub>Dibangun di atas mesin open-source <a href="https://zammad.org"><b>Zammad</b></a> • Antarmuka ditenagai oleh <a href="https://svelte.dev"><b>Svelte 5</b></a> & <a href="https://tailwindcss.com"><b>Tailwind CSS v4</b></a></sub>
</div>
