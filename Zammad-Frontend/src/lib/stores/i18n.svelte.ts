export type AppLocale = 'en' | 'id';

const STORAGE_KEY = 'brisk_locale_cache_v1';

const MESSAGES = {
	en: {
		// Sidebar & Global Navigation
		'nav.dashboard': 'Dashboard',
		'nav.tickets': 'Tickets',
		'nav.slaReports': 'Service Time',
		'nav.ratings': 'Agent Ratings',
		'nav.users': 'Users',
		'nav.activityLogs': 'Activity Logs',
		'nav.settings': 'Settings',
		'nav.profile': 'Profile',
		'nav.logout': 'Sign Out',
		'nav.newTicket': 'New',
		'nav.expandSidebar': 'Expand sidebar',
		'nav.collapseSidebar': 'Collapse sidebar',
		'nav.lightMode': 'Light Mode',
		'nav.darkMode': 'Dark Mode',

		// Roles
		'role.admin': 'Admin',
		'role.agent': 'Agent',
		'role.customer': 'Customer',
		'role.user': 'User',

		// Settings Categories
		'settings.cat.Manage': 'Manage',
		'settings.cat.Channels': 'Channels',
		'settings.cat.Settings': 'Settings',
		'settings.cat.System': 'System',

		// Settings Menu Items
		'settings.item.users': 'Users',
		'settings.item.groups': 'Groups',
		'settings.item.roles': 'Roles',
		'settings.item.organizations': 'Organizations',
		'settings.item.overviews': 'Overviews',
		'settings.item.text-modules': 'Text Modules',
		'settings.item.macros': 'Macros',
		'settings.item.tags': 'Tags',
		'settings.item.calendars': 'Calendars',
		'settings.item.slas': 'SLAs',
		'settings.item.pelayanan': 'Service Time',
		'settings.item.triggers': 'Triggers',
		'settings.item.public-links': 'Public Links',
		'settings.item.webhooks': 'Webhooks',
		'settings.item.schedulers': 'Scheduler',
		'settings.item.email': 'Email',
		'settings.item.telegram': 'Telegram',
		'settings.item.whatsapp': 'WhatsApp',
		'settings.item.web': 'Web & Form',
		'settings.item.branding': 'Branding',
		'settings.item.ai-assistant': 'AI Assistant',
		'settings.item.system-settings': 'System',
		'settings.item.security': 'Security',
		'settings.item.ticket-settings': 'Ticket',
		'settings.item.api': 'API & Tokens',
		'settings.item.maintenance': 'Maintenance',
		'settings.item.monitoring': 'Monitoring',
		'settings.item.sessions': 'Sessions',
		'settings.item.version': 'Version',
		'settings.restricted.title': 'Restricted Access',
		'settings.restricted.desc': 'Settings can only be accessed by Administrators.',

		// Common Actions & States
		'common.save': 'Save',
		'common.saveChanges': 'Save Changes',
		'common.saving': 'Saving...',
		'common.saved': 'Saved',
		'common.reset': 'Reset',
		'common.resetDefault': 'Reset Default',
		'common.resetting': 'Resetting...',
		'common.refresh': 'Refresh',
		'common.cancel': 'Cancel',
		'common.close': 'Close',
		'common.back': 'Back',
		'common.send': 'Send',
		'common.filter': 'Filter',
		'common.search': 'Search',
		'common.all': 'All',
		'common.loading': 'Loading...',
		'common.exportCsv': 'Export CSV',
		'common.online': 'Online',
		'common.offline': 'Offline',
		'common.active': 'Active',
		'common.inactive': 'Inactive',
		'common.settings': 'Settings',

		// Login Page
		'login.usernameLabel': 'Email or Username',
		'login.passwordLabel': 'Password',
		'login.rememberMe': 'Remember my session',
		'login.signIn': 'Sign In',
		'login.verifying': 'Verifying...',
		'login.success': 'Signed in...',

		// Dashboard
		'dashboard.title': 'Dashboard',
		'dashboard.subtitleStaff': 'Hello, {name} — operational service summary for today.',
		'dashboard.subtitleCustomer': 'Hello, {name} — track your service requests easily.',
		'dashboard.totalTickets': 'Total Incoming Tickets',
		'dashboard.allRecordedTickets': 'All recorded tickets',
		'dashboard.inProgress': 'Tickets In Progress',
		'dashboard.syncEvery30s': 'Sync every 30s',
		'dashboard.myRating': 'My Rating Performance',
		'dashboard.reviewsReceived': '{count} reviews received',
		'dashboard.recentQueue': 'Latest Ticket Queue',
		'dashboard.viewAllTickets': 'View All Tickets',
		'dashboard.recentActivity': 'Recent Activity',
		'dashboard.viewMore': 'View More',
		'dashboard.noTickets': 'No tickets recorded yet.',
		'dashboard.noActivity': 'No recent activity yet.',

		// Users Overview (/users)
		'users.title': 'Users',
		'users.subtitle': 'Monitor online status, login activity, and active tickets for agents and customers.',
		'users.live': 'Live',
		'users.totalActive': 'Total Active Users',
		'users.currentlyOnline': '{count} currently online',
		'users.activeStaff': 'Active Agents & Admins',
		'users.handlingTickets': '{count} handling tickets',
		'users.activeCustomers': 'Active Customers',
		'users.withActiveTickets': '{count} with active tickets',
		'users.tabAll': 'All',
		'users.tabStaff': 'Agents & Admins',
		'users.tabCustomers': 'Customers',
		'users.searchPlaceholder': 'Search name, email, or #ticket...',
		'users.filterActiveTickets': 'Has Active Tickets',
		'users.colUser': 'User',
		'users.colRole': 'Role',
		'users.colStatus': 'Status',
		'users.colLastOnline': 'Last Online',
		'users.colActiveTickets': 'Active Tickets',
		'users.activeNow': 'Active now',
		'users.neverLoggedIn': 'Never logged in',
		'users.justNow': 'Just now',
		'users.longOffline': 'Offline for a long time',
		'users.standby': 'Standby',
		'users.noTickets': 'No tickets',
		'users.ticketsRunning': '{count} active tickets',
		'users.empty': 'No users match the current filter.',
		'users.loading': 'Loading active users...',

		// Service Time (/sla-reports)
		'sla.title': 'Service Time Report',
		'sla.subtitle': 'Response time analysis, ticket resolution duration, and daily trends.',
		'sla.restrictedDesc': 'Service Time Report is only available for Agents and Administrators.',
		'sla.fromDate': 'From Date',
		'sla.toDate': 'To Date',
		'sla.group': 'Group',
		'sla.allGroups': 'All Groups',
		'sla.priority': 'Priority',
		'sla.allPriorities': 'All Priorities',
		'sla.searchTicket': 'Search Ticket',
		'sla.searchPlaceholder': 'Number / title...',
		'sla.totalClosed': 'Total Closed Tickets',
		'sla.under1Hour': '{count} closed in < 1 hour',
		'sla.avgDuration': 'Average Duration',
		'sla.avgMinutes': '{count} min average',
		'sla.minMax': 'Fastest / Slowest',
		'sla.rangeDesc': 'Resolution duration range',
		'sla.serviceLevel': 'Service Level',
		'sla.ofTickets': '{done} of {total} tickets',
		'sla.distribution': 'Duration Distribution',
		'sla.dailyTrend': 'Daily Average Trend',
		'sla.dailyTrendDesc': 'Average resolution duration (minutes) per date',
		'sla.ticketCount': '{count} tickets',

		// Profile (/profile)
		'profile.title': 'My Profile',
		'profile.subtitle': 'Manage your account identity, contact details, and password security.',
		'profile.changePhoto': 'Change Photo',
		'profile.uploading': 'Uploading...',
		'profile.customizeBanner': 'Customize Banner',
		'profile.closeBanner': 'Close Banner',
		'profile.personalTitle': 'Personal Data & Contact',
		'profile.personalDesc': 'Information displayed to teammates and customers on tickets.',
		'profile.firstName': 'First Name',
		'profile.lastName': 'Last Name',
		'profile.email': 'Email Address',
		'profile.department': 'Department / Unit',
		'profile.phone': 'Phone Number',
		'profile.securityTitle': 'Security & Password',
		'profile.securityDesc': 'Fill in only if you want to change your password.',
		'profile.newPassword': 'New Password',
		'profile.keepPasswordPlaceholder': 'Leave blank to keep current',
		'profile.passwordRulesTitle': 'Strong Password Requirements',

		// Branding (/settings/branding)
		'branding.title': 'Branding & Visual Customization',
		'branding.subtitle': 'Customize the portal look and preview changes live as you scroll.',
		'branding.openPreview': 'Open Preview',
		'branding.closePreview': 'Close Preview',
		'branding.section7Title': '7. White-Label Mode & System Localization',
		'branding.section7Desc': 'Control backend attribution badge visibility plus default system language and timezone.',
		'branding.poweredByLabel': 'Show "Powered by Zammad" Badge',
		'branding.poweredByDesc': 'Turn off if you want a clean full white-label look in the bottom-right corner.',
		'branding.defaultLocale': 'Default System Language',
		'branding.defaultTimezone': 'Default System Timezone',
		'branding.saveSuccess': 'Branding & visual theme saved successfully.'
	},
	id: {
		// Sidebar & Global Navigation
		'nav.dashboard': 'Dashboard',
		'nav.tickets': 'Tiket',
		'nav.slaReports': 'Waktu Pelayanan',
		'nav.ratings': 'Rating Agen',
		'nav.users': 'Pengguna',
		'nav.activityLogs': 'Log Aktivitas',
		'nav.settings': 'Pengaturan',
		'nav.profile': 'Profil',
		'nav.logout': 'Keluar',
		'nav.newTicket': 'Buat',
		'nav.expandSidebar': 'Perluas sidebar',
		'nav.collapseSidebar': 'Ciutkan sidebar',
		'nav.lightMode': 'Mode Terang',
		'nav.darkMode': 'Mode Gelap',

		// Roles
		'role.admin': 'Admin',
		'role.agent': 'Agent',
		'role.customer': 'Customer',
		'role.user': 'Pengguna',

		// Settings Categories
		'settings.cat.Manage': 'Kelola',
		'settings.cat.Channels': 'Saluran',
		'settings.cat.Settings': 'Pengaturan',
		'settings.cat.System': 'Sistem',

		// Settings Menu Items
		'settings.item.users': 'Pengguna',
		'settings.item.groups': 'Grup',
		'settings.item.roles': 'Role & Izin',
		'settings.item.organizations': 'Organisasi',
		'settings.item.overviews': 'Ringkasan',
		'settings.item.text-modules': 'Template Teks',
		'settings.item.macros': 'Makro',
		'settings.item.tags': 'Tag',
		'settings.item.calendars': 'Kalender',
		'settings.item.slas': 'SLA',
		'settings.item.pelayanan': 'Pelayanan',
		'settings.item.triggers': 'Pemicu',
		'settings.item.public-links': 'Tautan Publik',
		'settings.item.webhooks': 'Webhook',
		'settings.item.schedulers': 'Penjadwal',
		'settings.item.email': 'Email',
		'settings.item.telegram': 'Telegram',
		'settings.item.whatsapp': 'WhatsApp',
		'settings.item.web': 'Web & Formulir',
		'settings.item.branding': 'Branding',
		'settings.item.ai-assistant': 'Asisten AI',
		'settings.item.system-settings': 'Sistem',
		'settings.item.security': 'Keamanan',
		'settings.item.ticket-settings': 'Tiket',
		'settings.item.api': 'API & Token',
		'settings.item.maintenance': 'Pemeliharaan',
		'settings.item.monitoring': 'Pemantauan',
		'settings.item.sessions': 'Sesi Aktif',
		'settings.item.version': 'Versi',
		'settings.restricted.title': 'Akses Terbatas',
		'settings.restricted.desc': 'Halaman Pengaturan hanya dapat diakses oleh Administrator.',

		// Common Actions & States
		'common.save': 'Simpan',
		'common.saveChanges': 'Simpan Perubahan',
		'common.saving': 'Menyimpan...',
		'common.saved': 'Tersimpan',
		'common.reset': 'Reset',
		'common.resetDefault': 'Reset Default',
		'common.resetting': 'Mereset...',
		'common.refresh': 'Muat Ulang',
		'common.cancel': 'Batal',
		'common.close': 'Tutup',
		'common.back': 'Kembali',
		'common.send': 'Kirim',
		'common.filter': 'Filter',
		'common.search': 'Cari',
		'common.all': 'Semua',
		'common.loading': 'Memuat...',
		'common.exportCsv': 'Export CSV',
		'common.online': 'Online',
		'common.offline': 'Offline',
		'common.active': 'Aktif',
		'common.inactive': 'Nonaktif',
		'common.settings': 'Pengaturan',

		// Login Page
		'login.usernameLabel': 'Email atau Username',
		'login.passwordLabel': 'Kata Sandi',
		'login.rememberMe': 'Ingat sesi saya',
		'login.signIn': 'Masuk',
		'login.verifying': 'Memverifikasi...',
		'login.success': 'Berhasil masuk...',

		// Dashboard
		'dashboard.title': 'Dashboard',
		'dashboard.subtitleStaff': 'Halo, {name} — ringkasan operasional layanan hari ini.',
		'dashboard.subtitleCustomer': 'Halo, {name} — pantau permintaan layanan Anda dengan mudah.',
		'dashboard.totalTickets': 'Total Tiket Masuk',
		'dashboard.allRecordedTickets': 'Seluruh tiket tercatat',
		'dashboard.inProgress': 'Tiket Dalam Proses',
		'dashboard.syncEvery30s': 'Sinkron tiap 30 detik',
		'dashboard.myRating': 'Performa Rating Saya',
		'dashboard.reviewsReceived': '{count} ulasan diterima',
		'dashboard.recentQueue': 'Antrean Tiket Terbaru',
		'dashboard.viewAllTickets': 'Lihat Semua Tiket',
		'dashboard.recentActivity': 'Aktivitas Terbaru',
		'dashboard.viewMore': 'Lihat Lebih Lengkap',
		'dashboard.noTickets': 'Belum ada tiket tercatat.',
		'dashboard.noActivity': 'Belum ada aktivitas terbaru.',

		// Users Overview (/users)
		'users.title': 'Pengguna',
		'users.subtitle': 'Pantau status online, aktivitas login, dan tiket berjalan agen maupun customer.',
		'users.live': 'Live',
		'users.totalActive': 'Total Pengguna Aktif',
		'users.currentlyOnline': '{count} sedang online',
		'users.activeStaff': 'Agen & Admin Aktif',
		'users.handlingTickets': '{count} sedang mengerjakan tiket',
		'users.activeCustomers': 'Customer Aktif',
		'users.withActiveTickets': '{count} memiliki tiket berjalan',
		'users.tabAll': 'Semua',
		'users.tabStaff': 'Agen & Admin',
		'users.tabCustomers': 'Customer',
		'users.searchPlaceholder': 'Cari nama, email, atau #tiket...',
		'users.filterActiveTickets': 'Ada Tiket Berjalan',
		'users.colUser': 'Pengguna',
		'users.colRole': 'Role',
		'users.colStatus': 'Status',
		'users.colLastOnline': 'Terakhir Online',
		'users.colActiveTickets': 'Tiket Berjalan',
		'users.activeNow': 'Aktif sekarang',
		'users.neverLoggedIn': 'Belum pernah login',
		'users.justNow': 'Baru saja',
		'users.longOffline': 'Lama offline',
		'users.standby': 'Standby',
		'users.noTickets': 'Tidak ada tiket',
		'users.ticketsRunning': '{count} tiket berjalan',
		'users.empty': 'Tidak ada pengguna yang cocok dengan filter.',
		'users.loading': 'Memuat data pengguna aktif...',

		// Service Time (/sla-reports)
		'sla.title': 'Laporan Pelayanan',
		'sla.subtitle': 'Analisis waktu tanggap, durasi penyelesaian tiket, dan tren harian.',
		'sla.restrictedDesc': 'Halaman Laporan Pelayanan hanya tersedia untuk Agent dan Administrator.',
		'sla.fromDate': 'Dari Tanggal',
		'sla.toDate': 'Sampai Tanggal',
		'sla.group': 'Group',
		'sla.allGroups': 'Semua Group',
		'sla.priority': 'Prioritas',
		'sla.allPriorities': 'Semua Prioritas',
		'sla.searchTicket': 'Cari Tiket',
		'sla.searchPlaceholder': 'Nomor / judul...',
		'sla.totalClosed': 'Total Tiket Selesai',
		'sla.under1Hour': '{count} tiket selesai < 1 jam',
		'sla.avgDuration': 'Rata-Rata Durasi',
		'sla.avgMinutes': '{count} menit rata-rata',
		'sla.minMax': 'Tercepat / Terlama',
		'sla.rangeDesc': 'Rentang durasi penyelesaian',
		'sla.serviceLevel': 'Tingkat Pelayanan',
		'sla.ofTickets': '{done} dari {total} tiket',
		'sla.distribution': 'Durasi Pengerjaan',
		'sla.dailyTrend': 'Tren Rata-Rata Harian',
		'sla.dailyTrendDesc': 'Rata-rata durasi penyelesaian (menit) per tanggal',
		'sla.ticketCount': '{count} tiket',

		// Profile (/profile)
		'profile.title': 'Profil Saya',
		'profile.subtitle': 'Kelola identitas akun, informasi kontak, dan keamanan kata sandi Anda.',
		'profile.changePhoto': 'Ganti Foto',
		'profile.uploading': 'Mengunggah...',
		'profile.customizeBanner': 'Atur Banner',
		'profile.closeBanner': 'Tutup Banner',
		'profile.personalTitle': 'Data Pribadi & Kontak',
		'profile.personalDesc': 'Informasi yang ditampilkan kepada rekan tim dan pelanggan pada tiket.',
		'profile.firstName': 'Nama Depan',
		'profile.lastName': 'Nama Belakang',
		'profile.email': 'Alamat Email',
		'profile.department': 'Departemen / Unit Kerja',
		'profile.phone': 'No. Telepon',
		'profile.securityTitle': 'Keamanan & Kata Sandi',
		'profile.securityDesc': 'Isi hanya jika Anda ingin mengganti kata sandi.',
		'profile.newPassword': 'Kata Sandi Baru',
		'profile.keepPasswordPlaceholder': 'Biarkan kosong jika tetap',
		'profile.passwordRulesTitle': 'Syarat Kata Sandi Kuat',

		// Branding (/settings/branding)
		'branding.title': 'Branding & Kustomisasi Visual',
		'branding.subtitle': 'Ubah tampilan portal dan pantau langsung hasilnya saat menggulir halaman.',
		'branding.openPreview': 'Buka Pratinjau',
		'branding.closePreview': 'Tutup Pratinjau',
		'branding.section7Title': '7. Mode White-Label & Lokalisasi Sistem',
		'branding.section7Desc': 'Kontrol visibilitas badge atribusi mesin backend serta bahasa dan zona waktu default sistem.',
		'branding.poweredByLabel': 'Tampilkan Badge "Powered by Zammad"',
		'branding.poweredByDesc': 'Matikan opsi ini jika instansi/perusahaan Anda menginginkan tampilan full white-label bersih di pojok kanan bawah.',
		'branding.defaultLocale': 'Bahasa Sistem Default',
		'branding.defaultTimezone': 'Zona Waktu Sistem (Timezone)',
		'branding.saveSuccess': 'Branding & tema visual berhasil disimpan.'
	}
} as const;

export type TranslationKey = keyof (typeof MESSAGES)['en'];

export function normalizeLocale(raw?: string | null): AppLocale {
	if (!raw) return 'en';
	const lowered = raw.toLowerCase().trim();
	if (lowered.startsWith('id')) return 'id';
	return 'en';
}

function readCachedLocale(): AppLocale {
	if (typeof window === 'undefined') return 'en';
	try {
		return normalizeLocale(window.localStorage.getItem(STORAGE_KEY));
	} catch {
		return 'en';
	}
}

class I18nStore {
	locale = $state<AppLocale>(readCachedLocale());

	private persist(loc: AppLocale) {
		if (typeof window === 'undefined') return;
		try {
			window.localStorage.setItem(STORAGE_KEY, loc);
			document.documentElement.lang = loc;
		} catch {
			// Ignore storage errors
		}
	}

	syncFromLocaleCode(code?: string | null): void {
		const next = normalizeLocale(code);
		this.locale = next;
		this.persist(next);
	}

	setLocale(code: string): void {
		this.syncFromLocaleCode(code);
	}

	t(key: TranslationKey, params?: Record<string, string | number>): string {
		const dict = MESSAGES[this.locale] ?? MESSAGES.en;
		let text: string = dict[key] ?? MESSAGES.en[key] ?? key;
		if (params) {
			for (const [k, v] of Object.entries(params)) {
				text = text.replaceAll(`{${k}}`, String(v));
			}
		}
		return text;
	}

	raw(key: string, fallback: string): string {
		const dict = MESSAGES[this.locale] as Record<string, string>;
		const enDict = MESSAGES.en as Record<string, string>;
		return dict[key] ?? enDict[key] ?? fallback;
	}
}

export const i18n = new I18nStore();
