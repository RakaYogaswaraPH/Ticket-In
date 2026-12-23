# 🚀 Panduan Instalasi & Deployment Server — Brisk IT Helpdesk

Panduan ini disusun langkah demi langkah dengan bahasa yang praktis agar siapa pun—baik tim IT di instansi pemerintah, universitas, rumah sakit, sekolah, maupun perusahaan swasta—bisa memasang **Brisk IT Helpdesk** dari nol sampai siap melayani pengguna.

Kabar baiknya: karena seluruh komponen sudah dibungkus menggunakan Docker (termasuk proses *build* tampilan SvelteKit-nya), **kamu tidak perlu menginstal Ruby, PostgreSQL, Redis, atau Node.js secara manual di server**.

---

## Daftar Isi

1. [Kebutuhan Server & Perangkat Lunak](#1-kebutuhan-server--perangkat-lunak)
2. [Tahap 1: Persiapan Awal Server Linux](#2-tahap-1-persiapan-awal-server-linux)
3. [Tahap 2: Mengunduh Proyek & Mengatur Konfigurasi](#3-tahap-2-mengunduh-proyek--mengatur-konfigurasi)
4. [Tahap 3: Menyalakan Aplikasi Pertama Kali](#4-tahap-3-menyalakan-aplikasi-pertama-kali)
5. [Tahap 4: Pengaturan Awal Akun Admin & Kanal Layanan](#5-tahap-4-pengaturan-awal-akun-admin--kanal-layanan)
6. [Tahap 5 (Opsional): Memasang Domain Resmi & HTTPS Gratis](#6-tahap-5-opsional-memasang-domain-resmi--https-gratis)
7. [Tahap 6 (Opsional): Backup & Pindah Data Antar-Server](#7-tahap-6-opsional-backup--pindah-data-antar-server)
8. [Perawatan Rutin & Cara Update Versi Zammad](#8-perawatan-rutin--cara-update-versi-zammad)
9. [Solusi Cepat Kendala Umum (Troubleshooting)](#9-solusi-cepat-kendala-umum-troubleshooting)

---

## 1. Kebutuhan Server & Perangkat Lunak

Agar seluruh layanan—terutama mesin pencari **Elasticsearch** dan **Rails**—berjalan lega tanpa tersendat, siapkan mesin atau VPS dengan spesifikasi berikut:

| Komponen | Minimum (Uji Coba / Tim Kecil) | Rekomendasi Produksi (Instansi Aktif) |
| :--- | :--- | :--- |
| **Sistem Operasi** | Ubuntu 22.04 / 24.04 LTS atau Debian 12 | Ubuntu 24.04 LTS (64-bit) |
| **CPU** | 2 vCPU | 4 vCPU atau lebih |
| **RAM** | 4 GB *(wajib aktifkan Swap 2–4 GB)* | 8 GB atau lebih |
| **Penyimpanan** | 30 GB SSD | 60+ GB NVMe/SSD (menyesuaikan banyaknya lampiran tiket) |
| **Software Host** | Docker Engine, Docker Compose v2+, Git, Make | Ditambah Nginx & Certbot bila memakai domain HTTPS |

---

## 2. Tahap 1: Persiapan Awal Server Linux

Masuk ke server menggunakan SSH:

```bash
ssh nama_user@ALAMAT_IP_SERVER
```

### 2.1 Perbarui Paket Dasar
Pastikan peralatan dasar seperti `git`, `make`, dan `curl` sudah terpasang:

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y ca-certificates curl gnupg lsb-release git make rsync ufw
```

### 2.2 Atur Batas Memori Virtual untuk Elasticsearch *(Wajib)*
Elasticsearch membutuhkan batas *memory map* kernel Linux yang lebih longgar dibandingkan nilai bawaan Ubuntu. Kalau langkah ini dilewati, container Elasticsearch biasanya akan langsung mati beberapa detik setelah dinyalakan.

```bash
# Terapkan sekarang juga
sudo sysctl -w vm.max_map_count=262144

# Simpan permanen agar tidak kembali ke awal saat server restart
echo "vm.max_map_count=262144" | sudo tee -a /etc/sysctl.conf
sudo sysctl -p
```

### 2.3 Pasang Docker Engine & Docker Compose Resmi
Jika server belum memiliki Docker, jalankan rangkaian perintah resmi berikut:

```bash
# 1. Daftarkan kunci GPG resmi Docker
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

# 2. Tambahkan repositori Docker ke daftar paket APT
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# 3. Instal Docker beserta plugin Compose & Buildx
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# 4. Izinkan akunmu menjalankan perintah docker tanpa mengetik sudo terus-menerus
sudo usermod -aG docker $USER
newgrp docker

# 5. Pastikan Docker menyala otomatis setiap kali server booting
sudo systemctl enable --now docker containerd
docker --version && docker compose version
```

---

## 3. Tahap 2: Mengunduh Proyek & Mengatur Konfigurasi

Seluruh jalur di proyek ini sudah dirancang **relatif dan portabel**, jadi kamu bebas menaruhnya di `/opt/brisk-helpdesk`, `/srv/helpdesk`, atau `~/Zammad`. Sebagai contoh, kita pasang di `/opt/brisk-helpdesk`:

```bash
# 1. Clone repositori proyek utama ini
sudo mkdir -p /opt/ticket-in
sudo chown -R $USER:$USER /opt/ticket-in
git clone https://github.com/RakaYogaswaraPH/Ticket-In.git /opt/ticket-in
cd /opt/ticket-in

# 2. Unduh stack Docker resmi Zammad + buat konfigurasi awal otomatis
make setup
```

Pastikan isi folder `/opt/brisk-helpdesk` terlihat lengkap seperti ini:

```text
/opt/brisk-helpdesk/
├── Makefile
├── docker-compose.override.yml
├── .env.example
├── zammad-docker-compose/
├── Zammad-Backend/
└── Zammad-Frontend/
```

### Sesuaikan Port & Zona Waktu
Buat file `.env` awal menggunakan perintah otomatis dari `Makefile`, lalu sesuaikan isinya bila perlu:

```bash
make init-env
nano zammad-docker-compose/.env
```

Isi pengaturannya sangat ringkas:

```env
# Sesuaikan zona waktu instansi (contoh: Asia/Jakarta, Asia/Makassar, Asia/Jayapura)
TZ=Asia/Jakarta

# Port publik utama aplikasi yang akan diakses pengguna
# Gunakan 3000 atau 8080 (atau biarkan 3000 jika di depannya dipasang Nginx Domain SSL)
FRONTEND_PORT=8080

# Port internal Zammad Nginx — biarkan terkunci di 127.0.0.1 agar aman dari akses luar
ZAMMAD_BACKEND_BIND=127.0.0.1:8000
```

Cek apakah seluruh konfigurasi sudah terbaca valid oleh Docker:

```bash
make config
```
Jika muncul pesan `[OK] Konfigurasi Docker Compose valid dan portabel.`, berarti semuanya siap dinyalakan!

---

## 4. Tahap 3: Menyalakan Aplikasi Pertama Kali

Jalankan satu perintah berikut dari folder utama proyek:

```bash
make up
```

**Apa yang sedang dikerjakan perintah tersebut di belakang layar?**
1. Mengunduh *image* resmi Zammad, PostgreSQL, Redis, Memcached, dan Elasticsearch.
2. Membangun aplikasi tampilan baru (`Zammad-Frontend`) di dalam container sementara Node.js, lalu memindahkan hasil jadinya ke container `nginx:alpine` yang super ringan.
3. Menyuntikkan 28 file fitur tambahan dari `Zammad-Backend` ke mesin Zammad.
4. Menyalakan seluruh layanan dan menyiapkan database awal melalui `zammad-init`.

> ⏳ **Catatan waktu tunggu awal:** Khusus penyalaan pertama kali, Zammad membutuhkan waktu sekitar **2 hingga 5 menit** untuk mengisi struktur database awal. Kamu bisa memantau perkembangannya lewat:
> ```bash
> make ps
> make logs-be
> ```
> *(Tekan `Ctrl + C` kapan saja untuk keluar dari tampilan log tanpa mematikan layanan).*

Setelah status `zammad-railsserver` pada `make ps` berubah menjadi **`healthy`**, jalankan migrasi tabel tambahan (untuk mengaktifkan fitur **Rating Petugas**):

```bash
make migrate
```

Jika firewall (`ufw`) di server aktif, buka hanya port aplikasi utama yang kamu pilih (misalnya `8080`):

```bash
sudo ufw allow 8080/tcp
```

Sekarang buka browser dan kunjungi **`http://ALAMAT_IP_SERVER:8080`**!

---

## 5. Tahap 4: Pengaturan Awal Akun Admin & Kanal Layanan

### 5.1 Membuat Akun Administrator Pertama
Pada instalasi baru (*fresh install*), Zammad memerlukan inisialisasi akun Administrator pertama.
- Jika halaman pertama meminta pembuatan akun sistem awal atau kamu perlu membuat akun Admin pertama langsung lewat terminal tanpa membuka UI lama Zammad, kamu cukup menjalankan perintah sekali pakai ini dari folder proyek:
  ```bash
  docker compose --project-directory zammad-docker-compose exec zammad-railsserver bundle exec rails runner "
    Setting.set('system_init_done', true)
    admin = User.find_or_initialize_by(login: 'admin@instansi.id')
    admin.update!(
      firstname: 'Super',
      lastname: 'Admin',
      email: 'admin@instansi.id',
      password: 'PasswordKuat123!',
      active: true,
      role_ids: Role.where(name: ['Admin', 'Agent']).pluck(:id)
    )
    puts 'Akun Admin siap digunakan!'
  "
  ```
  *(Ganti email dan kata sandi sesuai keinginanmu, lalu langsung login melalui halaman masuk Brisk!)*

### 5.2 Mengatur Identitas Instansi, Email & Bot Telegram
Setelah masuk sebagai **Admin** di aplikasi Brisk:
1. Klik profilmu di pojok kiri bawah → pilih **Pengaturan**.
2. **Nama & Alamat Sistem**: Buka **System Settings**, atur *Organization* (nama instansi/perusahaanmu), *FQDN* (alamat domain atau IP server), dan *HTTP Type* (`http` atau `https`).
3. **Kanal Email**: Buka **Email** untuk menghubungkan akun IMAP/SMTP resmi instansi agar notifikasi email dan balasan tiket via email berjalan lancar.
4. **Kanal Bot Telegram & Rating Otomatis**:
   - Buat bot baru melalui `@BotFather` di Telegram dan salin **API Token**-nya.
   - Masuk ke **Pengaturan → Telegram**, tambahkan bot tersebut, pilih grup tujuan tiket masuk, dan simpan pesan sambutannya.
   -*(Catatan: Bot Telegram memerlukan alamat publik berprotokol **HTTPS** agar Telegram mau mengirimkan webhook pesan masuk & tombol rating).*

---

## 6. Tahap 5 (Opsional): Memasang Domain Resmi & HTTPS Gratis

Agar aplikasi tampil profesional menggunakan domain instansi (contoh: `helpdesk.instansi.go.id` atau `support.perusahaan.co.id`) lengkap dengan gembok keamanan SSL:

1. Arahkan *DNS A Record* domain tersebut ke IP publik servermu.
2. Ubah `zammad-docker-compose/.env` agar `FRONTEND_PORT=3000`, lalu jalankan `make up`.
3. Instal Nginx di server host beserta Certbot:
   ```bash
   sudo apt install -y nginx certbot python3-certbot-nginx
   ```
4. Buat file konfigurasi `/etc/nginx/sites-available/brisk-helpdesk`:
   ```nginx
   server {
       listen 80;
       server_name helpdesk.instansi.go.id; # Ganti dengan domain milikmu

       client_max_body_size 50M;

       location / {
           proxy_pass http://127.0.0.1:3000;
           proxy_http_version 1.1;
           proxy_set_header Upgrade $http_upgrade;
           proxy_set_header Connection "upgrade";
           proxy_set_header Host $http_host;
           proxy_set_header X-Real-IP $remote_addr;
           proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
           proxy_set_header X-Forwarded-Proto $scheme;
           proxy_read_timeout 300s;
       }
   }
   ```
5. Aktifkan konfigurasi dan minta sertifikat SSL gratis dari Let's Encrypt:
   ```bash
   sudo ln -sf /etc/nginx/sites-available/brisk-helpdesk /etc/nginx/sites-enabled/
   sudo nginx -t && sudo systemctl reload nginx
   sudo certbot --nginx -d helpdesk.instansi.go.id
   ```
6. Buka firewall untuk HTTP & HTTPS (`sudo ufw allow 80,443/tcp`), lalu perbarui pengaturan **FQDN** (`helpdesk.instansi.go.id`) dan **HTTP Type** (`https`) di menu **Pengaturan → System Settings** dalam aplikasi Brisk.

---

## 7. Tahap 6 (Opsional): Backup & Pindah Data Antar-Server

Kalau kamu sudah punya data tiket dari komputer development atau server sebelumnya dan ingin memindahkannya ke server baru:

### Di Server Lama (Membuat Cadangan)
```bash
# 1. Cadangkan isi database PostgreSQL
docker exec zammad-docker-compose-zammad-postgresql-1 \
  pg_dump -U zammad -Fc zammad_production > ~/zammad_backup.dump

# 2. Cadangkan seluruh file lampiran tiket (storage)
docker run --rm \
  -v zammad-docker-compose_zammad-storage:/source \
  -v "$HOME":/backup \
  alpine tar czf /backup/zammad_storage.tar.gz -C /source .
```

### Di Server Baru (Memulihkan Cadangan)
Kirim kedua file (`zammad_backup.dump` dan `zammad_storage.tar.gz`) ke folder *home* (`~/`) di server baru, lalu jalankan dari dalam folder proyek:

```bash
# 1. Matikan pekerja Rails sementara, nyalakan hanya database PostgreSQL
make down
docker compose --project-directory zammad-docker-compose up -d zammad-postgresql

# 2. Pulihkan isi database (tunggu beberapa detik sampai postgres siap)
docker exec -i zammad-docker-compose-zammad-postgresql-1 \
  pg_restore -U zammad -d zammad_production --clean --if-exists < ~/zammad_backup.dump

# 3. Pulihkan file lampiran tiket
docker run --rm \
  -v zammad-docker-compose_zammad-storage:/target \
  -v "$HOME":/backup \
  alpine tar xzf /backup/zammad_storage.tar.gz -C /target

# 4. Nyalakan seluruh sistem, jalankan migrasi, dan bangun ulang indeks pencarian
make up
make migrate
make searchindex
make stats
```

---

## 8. Perawatan Rutin & Cara Update Versi Zammad

### Mengupdate Tampilan atau Fitur Kustom
Setiap kali timmu menarik perubahan kode terbaru (`git pull`) di server:
- Jika yang berubah adalah tampilan di `Zammad-Frontend/`: cukup jalankan **`make build-fe`**.
- Jika yang berubah adalah logika Ruby di `Zammad-Backend/`: cukup jalankan **`make restart-be`** (dan **`make migrate`** bila ada migrasi database baru).

### Menaikkan Versi Zammad Resmi (Upstream Upgrade)
1. Masuk ke folder `zammad-docker-compose` dan tarik pembaruan resmi:
   ```bash
   cd zammad-docker-compose && git pull && cd ..
   ```
2. Pastikan 7 file *override* di `Zammad-Backend` (daftar lengkapnya tercatat di [`STRUKTUR_PROYEK.md`](./STRUKTUR_PROYEK.md#8-aturan-emas-agar-tetap-aman-saat-upgrade-zammad)) masih kompatibel dengan versi baru tersebut.
3. Unduh *image* baru dan nyalakan ulang layanan:
   ```bash
   make pull-upstream
   make up
   make migrate
   ```

---

## 9. Solusi Cepat Kendala Umum (Troubleshooting)

- **Container `zammad-elasticsearch` mati sendiri setelah menyala:**
  Hampir selalu disebabkan oleh `vm.max_map_count` yang belum disetel ke `262144` atau RAM server yang habis tanpa Swap. Ulangi langkah **2.2** lalu jalankan `make up`.
- **Pencarian tiket atau daftar tiket terasa tidak sinkron sehabis restore database:**
  Indeks pencarian perlu disegarkan ulang. Jalankan `make searchindex`.
- **Muncul pesan *"Akun sedang masuk di sesi lain"* padahal baru mau masuk:**
  Fitur keamanan *Single-Session Enforcement* mendeteksi sesi sebelumnya belum menekan tombol *Keluar* (misal browser tertutup paksa). Admin dapat menghapus sesi gantung tersebut lewat menu **Pengaturan → Sessions**.
- **Pengiriman email gagal saat membalas tiket:**
  Periksa kembali host, port, dan akun kredensial SMTP di menu **Pengaturan → Email** pada antarmuka Admin.
