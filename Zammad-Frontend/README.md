# Zammad-Frontend — Antarmuka Modern Brisk (Svelte 5 + Tailwind CSS v4)

Folder ini berisi aplikasi *Single-Page Application* (SPA) modern yang menggantikan tampilan bawaan Zammad untuk pengguna akhir, petugas (*agent*), dan administrator.

## Teknologi Utama

- **Svelte 5 (Runes Mode)** & **SvelteKit 3** (`@sveltejs/adapter-static`)
- **Tailwind CSS v4** + komponen UI bergaya `shadcn-svelte` / `bits-ui`
- **Lucide Icons**, **Zod**, **Superforms**, dan **DOMPurify**
- **Nginx Reverse Proxy** (`nginx.conf` & multi-stage `Dockerfile`) untuk menyajikan aset statis sekaligus meneruskan `/api`, `/ws`, `/graphql`, `/auth`, dan `/assets` ke container Zammad internal.

## Menjalankan Saat Development

Pastikan stack Zammad sudah berjalan (`make up` dari folder induk), lalu jalankan:

```bash
# Dari folder induk Zammad/
make dev-fe

# Atau langsung dari dalam folder Zammad-Frontend/
npm install
npm run dev
```

Vite dev server otomatis meneruskan request API dan WebSocket ke `http://127.0.0.1:8000` (dapat diubah lewat variabel `ZAMMAD_DEV_PROXY_TARGET`).

Untuk memeriksa tipe data dan membangun versi produksi:

```bash
npm run check
npm run build
```

Lihat dokumentasi menyeluruh di [`../docs/STRUKTUR_PROYEK.md`](../docs/STRUKTUR_PROYEK.md) dan [`../docs/PANDUAN_INSTALASI.md`](../docs/PANDUAN_INSTALASI.md).
