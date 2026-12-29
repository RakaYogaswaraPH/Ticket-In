# Laporan Audit UI Responsiveness & Mobile UI — `Zammad-Frontend` (SvelteKit 5)

- **Tanggal Audit**: 2026-12-29
- **URL Frontend Lokal**: `http://localhost:3000`
- **Scope**: Hanya `Zammad-Frontend/` (`Zammad-Backend/` dan `zammad-docker-compose/` tidak disentuh)
- **Status Kode Produksi**: **Tidak ada** file kode produksi yang diubah (menunggu review laporan).
- **Static Type & Svelte Check (`npm --prefix Zammad-Frontend run check`)**: **0 errors, 0 warnings**
- **Pengujian Live Headless Browser**: Firefox 162 (`--headless`, W3C WebDriver BiDi) melalui [ui-responsive-audit.mjs](file:///home/kestrel_callahan/Desktop/Zammad/tests/ui-responsive-audit.mjs)

---

## 1. Ringkasan Eksekutif

Audit dilakukan secara **hybrid**:
1. **Live Headless Browser (Firefox BiDi)** pada `http://localhost:3000/login` di seluruh 5 viewport (`360x800`, `390x844`, `768x1024`, `1280x800`, `1920x1080`).
2. **Inspeksi Statis Komponen Svelte & Tailwind v4** pada seluruh rute Desktop & Mobile (`+layout.svelte`, `AppShell.svelte`, `mobile/*`, `login`, `+page.svelte`, `tickets/*`, `profile`, `users`, `sla-reports`, `ratings`, `activity-logs`, `BannerCropModal`, `UserAvatarHoverCard`, `AiChatWidget`, `button.svelte`, `ThemeToggle.svelte`).

*(Catatan: Halaman terautentikasi belum dapat diuji secara live karena kredensial akun login test `UI_TEST_EMAIL` / `UI_TEST_PASSWORD` belum disuplai. Skrip [ui-responsive-audit.mjs](file:///home/kestrel_callahan/Desktop/Zammad/tests/ui-responsive-audit.mjs) sudah siap menguji seluruh halaman terautentikasi begitu kredensial diberikan.)*

### Ringkasan Temuan

| ID | Severity | Kategori | Ringkasan |
| --- | :---: | --- | --- |
| `RESP-01` | **High** | Routing & Switch Desktop/Mobile | Deteksi mobile tidak reaktif terhadap resize, `iPad` dipaksa ke Mobile UI, toggle "Desktop" satu arah (tidak ada tombol kembali ke Mobile), dan fitur staff tidak memiliki rute mobile |
| `RESP-02` | **High** | Paritas Fitur & Komponen Mobile | Fitur notifikasi toast, catatan internal, rating tiket, dan AI chat hilang di Mobile UI; `UserAvatarHoverCard` berbasis hover (`w-72`) dipakai di chat mobile dan menautkan ke rute desktop (`/users/:id`, `/tickets/:id`) |
| `RESP-03` | **High** | Touch Target `< 44×44px` | Banyak tombol, ikon header, pill filter, checkbox, dan tombol modal berukuran `14px–40px` pada mobile & tablet (termasuk temuan live di `/login` tablet `768x1024`) |
| `RESP-04` | **High** | Overflow Form & Bubble Chat | Toolbar balasan Agent di `/mobile/tickets/[id]` berisi 4 tombol tanpa `flex-wrap` (rawan meluap di `360px`/`390px`); plain-text bubble tanpa `break-words` rawan overflow untuk URL panjang |
| `RESP-05` | **Medium** | Safe-Area & Floating Widgets | Belum ada `env(safe-area-inset-bottom)` di bottom nav / sticky composer; potensi tumpang tindih antara `PoweredByZammad`, `AiChatWidget`, dan `NotificationToaster` pada layar kecil mode desktop |
| `RESP-06` | **Medium** | Modal, Grid & Scroll Tabel | `BannerCropModal` belum memiliki `max-h-[90dvh] overflow-y-auto`; `grid-cols-2` sempit pada `/mobile/profile` di `360px`; `overflow-hidden` pada wrapper `/login`; tabel memerlukan scroll horizontal di tablet `768px` |
| `RESP-07` | **Low** | Konsistensi Breakpoint | Campuran breakpoint viewport (`md` 768px vs `lg` 1024px) dan container query (`@lg`–`@4xl`) tanpa panduan standar |

---

## 2. Mekanisme Breakpoint & Switch Desktop vs Mobile UI

| Mekanisme | Lokasi | Ambang Batas | Perilaku |
| --- | --- | :---: | --- |
| Deteksi Mobile JS | [mobile.ts](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/utils/mobile.ts#L3-L8) | `window.innerWidth < 768` atau UA mobile (`Android`, `iPhone`, `iPad`, dll.) | Mengembalikan `true` untuk redirect ke `/mobile` |
| Penyimpanan Override Desktop | [mobile.ts](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/utils/mobile.ts#L10-L22) | `sessionStorage['brisk_force_desktop'] === '1'` | Menonaktifkan auto-redirect ke `/mobile` dalam tab sesi |
| Auto-Redirect Router | [+layout.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/+layout.svelte#L93-L123) | Saat `$effect` berjalan | Mengarahkan `/tickets/:id` → `/mobile/tickets/:id`, `/tickets/new` → `/mobile/new`, `/profile` → `/mobile/profile`, selainnya → `/mobile` |
| Layout Login | [login/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/login/+page.svelte#L82-L275) | `md` (`768px`) | Dua DOM terpisah: `md:hidden` (Mobile) dan `hidden md:flex` (Desktop & Tablet) |
| Shell Desktop / Sidebar Drawer | [AppShell.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/components/layout/AppShell.svelte#L159-L163) | `lg` (`1024px`) | Drawer geser di `< 1024px`, sticky sidebar collapsible (`68px` / `256px`) di `>= 1024px` |
| Container Queries Konten | [AppShell.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/components/layout/AppShell.svelte#L368) | `@md`, `@lg`, `@xl`, `@2xl`, `@3xl`, `@4xl` | `<main class="@container">` membuat grid kartu dan kolom menyesuaikan lebar area konten (bukan lebar viewport mentah) |

---

## 3. Hasil Pengujian Live Headless Browser (Firefox BiDi)

Pengujian dijalankan terhadap `http://localhost:3000/login` (setelah `BriskPreloader` selesai) pada 5 viewport:

| Viewport | Dimensi | Layout Aktif | `scrollWidth` / `clientWidth` | Horizontal Overflow | Elemen Clipping | Overlap Non-Intentional | Console Errors | Asset Errors | Touch Target `< 44×44px` |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Mobile Small | `360x800` | `mobile-login` | `360 / 360` | **Tidak (PASS)** | `0` | `0` | `0` | `0` | **2** (`checkbox 16×16`, `Powered by Zammad 154×26.5`) |
| Mobile Standard | `390x844` | `mobile-login` | `390 / 390` | **Tidak (PASS)** | `0` | `0` | `0` | `0` | **2** (`checkbox 16×16`, `Powered by Zammad 154×26.5`) |
| Tablet | `768x1024` | `desktop-login` | `768 / 768` | **Tidak (PASS)** | `0` | `0` | `0` | `0` | **6** (`input email 349×40`, `input pw 349×40`, `btn Lihat sandi 40×40`, `checkbox 14×14`, `btn Masuk 349×40`, `Powered by Zammad 154×26.5`) |
| Desktop | `1280x800` | `desktop-login` | `1280 / 1280` | **Tidak (PASS)** | `0` | `0` | `0` | `0` | N/A (non-touch) |
| Desktop FHD | `1920x1080` | `desktop-login` | `1920 / 1920` | **Tidak (PASS)** | `0` | `0` | `0` | `0` | N/A (non-touch) |

> **Catatan overlap**: Satu-satunya overlap yang terdeteksi adalah tombol ikon mata (`Lihat sandi`) di dalam padding kanan input kata sandi (`intentionalOverlay: true`), sehingga bukan bug visual.

---

## 4. Matriks Status Responsiveness per Halaman × 5 Viewport

| Halaman / Rute | 360×800 | 390×844 | 768×1024 | 1280×800 | 1920×1080 | Metode Audit |
| --- | :---: | :---: | :---: | :---: | :---: | :---: |
| `/login` | **WARN** (touch target checkbox & badge) | **WARN** (touch target checkbox & badge) | **WARN** (6 kontrol `<44px` karena pakai layout desktop) | **PASS** | **PASS** | Live Firefox + Statis |
| `/` Dashboard | Dialihkan ke `/mobile` (`RESP-01`) | Dialihkan ke `/mobile` (`RESP-01`) | **PASS** (layout @lg/@3xl; sidebar drawer `<1024px`) | **PASS** | **PASS** | Statis |
| `/tickets` (Desktop) | Dialihkan ke `/mobile` (jika paksa desktop: scroll tabel `min-w-[680px]`) | Sama | **WARN** (tabel `min-w-[680px]` scroll horizontal dalam card) | **PASS** | **PASS** | Statis |
| `/mobile` (List Tiket) | **WARN** (tombol Refresh & tab filter `<44px`) | **WARN** (tombol Refresh & tab filter `<44px`) | N/A *(hanya via UA/akses langsung)* | N/A | N/A | Statis |
| `/tickets/[id]` (Desktop) | Dialihkan ke `/mobile/tickets/:id` | Sama | **PASS** (stacked 1 kolom hingga `@4xl`; plain-text perlu `break-words`) | **PASS** | **PASS** | Statis |
| `/mobile/tickets/[id]` | **FAIL** (toolbar 4 tombol Agent tanpa `flex-wrap` + `<44px` + plain-text overflow) | **WARN** (toolbar rapat + `<44px` + `UserAvatarHoverCard` hover-only) | N/A | N/A | N/A | Statis |
| `/tickets/new` & `/mobile/new` | **WARN** (tinggi `<select>`/`<Input>`/`<Button>` `36–40px` di `/mobile/new`) | **WARN** (sama) | **PASS** | **PASS** | **PASS** | Statis |
| `/profile` & `/mobile/profile` | **WARN** (`grid-cols-2` sempit di 360px + tombol ikon `<44px`) | **WARN** (tombol avatar/trash/eye/save `<44px`) | **WARN** (`BannerCropModal` perlu `max-h-[90dvh]`) | **PASS** | **PASS** | Statis |
| Navigasi (`AppShell` / `mobile/+layout`) | **WARN** (header buttons `28–30px`, belum ada safe-area inset) | **WARN** (sama) | **WARN** (header Icon buttons `32px` di tablet) | **PASS** | **PASS** | Statis |

---

## 5. Detail Lokasi Komponen Svelte yang Bermasalah

### `[RESP-01]` Mekanisme Deteksi & Switch Desktop ↔ Mobile Tidak Reaktif & Satu Arah *(High)*
- [mobile.ts](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/utils/mobile.ts#L3-L8):
  - Memasukkan `iPad` ke dalam regex `mobileUa` sehingga tablet besar / iPad Pro dipaksa memakai UI `/mobile` yang sangat minimalis.
  - Tidak ada event listener `resize` / `matchMedia('(max-width: 767px)')`, sehingga saat pengguna mengubah ukuran jendela browser dari desktop ke `< 768px`, redirect ke `/mobile` tidak terpicu otomatis (dan sebaliknya saat diperbesar ke desktop).
- [+layout.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/+layout.svelte#L93-L123):
  - Hanya melakukan redirect satu arah ke `/mobile` (semua rute staff seperti `/sla-reports`, `/ratings`, `/users`, `/activity-logs`, `/settings/*` diarahkan ke `/mobile` tanpa halaman padanan).
- [mobile/+layout.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/+layout.svelte#L18-L21) & [AppShell.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/components/layout/AppShell.svelte):
  - Ada tombol **"Desktop"** di Mobile UI untuk pindah ke `/`, tetapi **tidak ada** tombol **"Versi Mobile"** di `AppShell.svelte` untuk kembali ke `/mobile` tanpa menutup tab / menghapus `sessionStorage`.

### `[RESP-02]` Paritas Fitur Mobile UI & `UserAvatarHoverCard` Tidak Ramah Sentuh *(High)*
- [mobile/+layout.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/+layout.svelte#L31): Memanggil `notifications.startPolling()`, namun tidak merender `<NotificationToaster />`, `<SuccessToastHost />`, maupun `<AiChatWidget />`.
- [mobile/tickets/[id]/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/tickets/[id]/+page.svelte#L157): `internal: false` di-hardcode sehingga Agent tidak bisa menulis Catatan Internal, tidak bisa mengubah priority/group/owner, dan Customer tidak bisa mengirim Rating tiket dari Mobile UI.
- [mobile/tickets/[id]/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/tickets/[id]/+page.svelte#L266-L331) & [UserAvatarHoverCard.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/components/UserAvatarHoverCard.svelte#L119-L128): Popover `w-72` hanya mengandalkan `onmouseenter`/`onfocusin`, menautkan ke rute desktop (`/users/:id`, `/tickets/:id`), dan pada sisi kanan/kiri layar kecil berisiko terpotong.

### `[RESP-03]` Touch Target Kurang dari `44×44px` *(High)*
- **Live Finding di `/login` Tablet (`768x1024`)**: [login/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/login/+page.svelte#L371-L432) merender varian desktop (`h-10` / `40px`, checkbox `14×14px`, tombol mata `40×40px`), sehingga 6 elemen `< 44px`. Pada mobile `< 768px`, input & submit sudah `h-11` (`44px`), namun checkbox `size-4` (`16×16px`) dan link `Powered by Zammad` (`26.5px`) masih di bawah target sentuh.
- [button.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/components/ui/button/button.svelte#L18-L25): Ukuran default `h-8` (`32px`), `sm` `h-7` (`28px`), `icon` `size-8` (`32px`).
- [mobile/+layout.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/+layout.svelte#L49-L61): `ThemeToggle compact` (`size-7.5` / `30px`) dan tombol `Desktop` (`py-1` / ~`26px`).
- [mobile/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/+page.svelte#L78-L109): Tombol `Muat Ulang` (~`30px`) dan tab filter `Semua/Aktif/Selesai` (~`26px`).
- [mobile/tickets/[id]/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/tickets/[id]/+page.svelte#L223-L505): Tombol kembali (`size-8`), tombol `Simpan` (`h-6.5` / `26px`), pill status (`py-1`), tombol hapus lampiran (`size-3` tanpa padding), dan tombol toolbar reply (`h-8` / `32px`).
- [mobile/profile/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/profile/+page.svelte#L345-L565): Tombol kamera (`size-6`), avatar history (`size-9`), tombol hapus avatar (`size-4`), input (`h-9`), ikon lihat password, dan tombol simpan (`h-10`).
- [AppShell.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/components/layout/AppShell.svelte#L189-L364) & [ThemeToggle.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/components/layout/ThemeToggle.svelte#L18-L20): Tombol hamburger menu, close sidebar, dan mute sound (`size-8` / `32px`).

### `[RESP-04]` Risiko Overflow Horizontal pada Toolbar Reply & Teks Panjang *(High)*
- [mobile/tickets/[id]/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/tickets/[id]/+page.svelte#L448-L506): Untuk role Agent, baris tombol di bawah textarea merender 4 tombol (`File`, `Status`, `Waktu Pelayanan`, `Kirim`) dalam `flex items-center justify-between gap-2` **tanpa `flex-wrap`**. Pada lebar `360px` (area dalam form hanya ~`312px`), keempat tombol berisiko meluap atau terpotong ke kanan.
- [mobile/tickets/[id]/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/tickets/[id]/+page.svelte#L287) & [tickets/[id]/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/tickets/[id]/+page.svelte#L581): Pesan plain-text memakai `<p class="whitespace-pre-wrap">` tanpa `break-words` / `overflow-wrap: anywhere`, sehingga URL atau string panjang tanpa spasi dapat mendorong lebar bubble keluar viewport.

### `[RESP-05]` Safe-Area Inset & Risiko Tumpang Tindih Floating Widgets *(Medium)*
- [mobile/+layout.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/+layout.svelte#L66-L76) & [mobile/tickets/[id]/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/tickets/[id]/+page.svelte#L340): Bottom navigation (`h-15`) dan sticky reply box (`bottom-16`) belum menambahkan `pb-[env(safe-area-inset-bottom)]` untuk iPhone ber-home-indicator.
- [PoweredByZammad.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/components/brand/PoweredByZammad.svelte#L13) (`fixed right-3 bottom-3 z-30`), [AiChatWidget.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/components/ai/AiChatWidget.svelte#L103), dan [NotificationToaster.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/components/layout/NotificationToaster.svelte#L17) (`fixed bottom-4 left-4 z-50`) berpotensi saling menutupi bila mode desktop dibuka pada layar `< 640px`.

### `[RESP-06]` Modal Height, Form 2-Kolom Sempit & Wrapper Overflow *(Medium)*
- [BannerCropModal.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/lib/components/profile/BannerCropModal.svelte#L191-L216): Modal belum memiliki `max-h-[90dvh] overflow-y-auto`, sehingga di viewport mobile landscape atau layar pendek tombol `Terapkan Banner` bisa terpotong di bawah fold.
- [mobile/profile/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/mobile/profile/+page.svelte#L444-L489): Form `Nama Depan/Belakang` dan `Unit/No. Telepon` menggunakan `grid-cols-2` tetap (setiap input hanya ~`145px` di layar `360px`); lebih nyaman memakai `grid-cols-1 sm:grid-cols-2`.
- [login/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/login/+page.svelte#L71): Outer container memakai `overflow-hidden` (disarankan `overflow-x-clip` agar konten masih dapat di-scroll vertikal jika tinggi layar sangat pendek atau saat virtual keyboard terbuka).
- [tickets/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/tickets/+page.svelte#L207-L208), [users/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/users/+page.svelte#L386-L387), [sla-reports/+page.svelte](file:///home/kestrel_callahan/Desktop/Zammad/Zammad-Frontend/src/routes/sla-reports/+page.svelte#L446-L447): Tabel dibungkus `overflow-x-auto` (baik, tidak merusak halaman), tetapi kolom tetap menggunakan `min-w-[680px]`–`min-w-[760px]` sehingga pada tablet `768px` dengan drawer tertutup pengguna tetap perlu scroll horizontal.

### `[RESP-07]` Inkonsistensi Breakpoint *(Low)*
- Switch JS mobile memakai `< 768px`, `/login` memakai `md` (`768px`), sementara `AppShell.svelte` memakai `lg` (`1024px`) untuk sidebar drawer. Disarankan menstandarkan perilaku tablet (`768px–1023px`) dalam panduan desain proyek.

---

## 6. Daftar Prioritas Perbaikan

| Prioritas | Target | Rencana Perbaikan |
| --- | --- | --- |
| **P0** | `RESP-04` | Tambahkan `flex-wrap` dan rapikan label tombol toolbar reply Agent di `/mobile/tickets/[id]`; tambahkan `break-words` (`overflow-wrap: anywhere`) pada semua bubble pesan plain-text di desktop & mobile |
| **P0** | `RESP-03` | Naikkan touch target ke minimal `44×44px` (`min-h-11 min-w-11` atau area klik via padding) pada navigasi mobile, tombol reply/aksi mobile, kontrol tablet `/login`, dan tombol header `AppShell` |
| **P1** | `RESP-01` | Keluarkan `iPad` dari regex paksa mobile (atau sesuaikan dengan `matchMedia`), tambahkan sinkronisasi resize, dan sediakan tombol kembali ke "Versi Mobile" pada `AppShell` saat `brisk_force_desktop=1` |
| **P1** | `RESP-02` | Matikan hover popover desktop (`UserAvatarHoverCard`) di `/mobile/tickets/[id]` dan tampilkan toast notifikasi/rating/catatan internal di Mobile UI sesuai role |
| **P2** | `RESP-05`, `RESP-06`, `RESP-07` | Tambahkan `safe-area-inset-bottom`, `max-h-[90dvh] overflow-y-auto` pada `BannerCropModal`, `grid-cols-1 sm:grid-cols-2` pada `/mobile/profile`, dan `overflow-x-clip` pada `/login` |

---

## 7. Cara Menjalankan Ulang Pengujian Live untuk Halaman Terautentikasi

Setelah menyiapkan akun test lokal, jalankan perintah berikut untuk melengkapi matriks live di seluruh halaman (`Dashboard`, `Tiket`, `Detail/Reply`, `Buat Tiket`, `Profil`, dan seluruh rute `/mobile/*`):

```bash
UI_FRONTEND_URL=http://localhost:3000 \
UI_TEST_EMAIL="akun-test@example.com" \
UI_TEST_PASSWORD="PasswordTest!" \
UI_TEST_TICKET_ID="1" \
node tests/ui-responsive-audit.mjs
```
