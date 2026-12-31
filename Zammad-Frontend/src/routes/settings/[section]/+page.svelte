<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { page } from '$app/state';
	import { api, ApiError } from '#lib/api/client.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { toast } from '#lib/stores/toast.svelte.js';
	import type { ZammadLookupItem } from '#lib/types/zammad.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import {
		RefreshCw,
		AlertCircle,
		Search,
		Plus,
		Trash2,
		Save,
		X,
		Pencil,
		RotateCcw
	} from '@lucide/svelte';

	type SectionMode = 'list' | 'settings' | 'kv';
	type CreateKind =
		| 'tag'
		| 'text_module'
		| 'public_link'
		| 'webhook'
		| 'macro'
		| 'trigger'
		| 'overview'
		| 'job';

	const sectionDescriptionsEn: Record<string, string> = {
		overviews: 'Ticket queue views based on status, group, and owner conditions.',
		'text-modules': 'Reusable text snippets to speed up agent ticket replies.',
		macros: 'One-click quick actions to update ticket status, priority, group, or tags.',
		tags: 'Manage labels/tags for categorizing tickets.',
		calendars: 'Timezones and business hours used for SLA calculations.',
		triggers: 'Automation rules executed when tickets are created or updated.',
		'public-links': 'Quick links displayed on public/login pages.',
		webhooks: 'Automated HTTP payload integration with external services.',
		schedulers: 'Scheduled background jobs to process tickets periodically.',
		web: 'Customer web portal and ticket submission form settings.',
		'system-settings': 'Domain (FQDN), HTTP/HTTPS protocol, network, and storage configuration.',
		security: 'Password policy, login attempt limits, sessions, and 2FA authentication.',
		'ticket-settings': 'Ticket numbering format, Ticket Hook prefix, and automatic behavior.',
		api: 'REST API access permissions for Token and Password authentication.',
		maintenance: 'Enable maintenance mode and announcement message on the login page.',
		monitoring: 'Backend service health status and background job queues.',
		sessions: 'Active logged-in user sessions (useful for terminating stale sessions).',
		version: 'Running Zammad backend engine version information.'
	};

	interface SectionConfig {
		title: string;
		description: string;
		endpoint: string;
		mode: SectionMode;
		areas?: string[];
		settingNames?: string[];
		canCreate?: CreateKind;
		canEdit?: boolean;
		canDelete?: boolean;
		canToggleActive?: boolean;
	}

	const sectionConfigs: Record<string, SectionConfig> = {
		// Manage
		overviews: {
			title: 'Overviews',
			description: 'Daftar tampilan antrean tiket berdasarkan kondisi status, grup, dan pemilik.',
			endpoint: '/api/v1/overviews',
			mode: 'list',
			canCreate: 'overview',
			canEdit: true,
			canToggleActive: true,
			canDelete: true
		},
		'text-modules': {
			title: 'Text Modules',
			description: 'Snippet teks siap pakai untuk mempercepat balasan tiket petugas.',
			endpoint: '/api/v1/text_modules',
			mode: 'list',
			canCreate: 'text_module',
			canEdit: true,
			canToggleActive: true,
			canDelete: true
		},
		macros: {
			title: 'Macros',
			description: 'Tindakan cepat satu klik untuk mengubah status, prioritas, grup, atau tag tiket.',
			endpoint: '/api/v1/macros',
			mode: 'list',
			canCreate: 'macro',
			canEdit: true,
			canToggleActive: true,
			canDelete: true
		},
		tags: {
			title: 'Tags',
			description: 'Kelola daftar label/tag pengelompokan tiket.',
			endpoint: '/api/v1/tag_list',
			mode: 'list',
			canCreate: 'tag',
			canEdit: true,
			canDelete: true
		},
		calendars: {
			title: 'Calendars',
			description: 'Zona waktu dan jam operasional layanan untuk perhitungan SLA.',
			endpoint: '/api/v1/calendars',
			mode: 'list',
			canEdit: true,
			canDelete: true
		},
		triggers: {
			title: 'Triggers',
			description: 'Aturan otomatisasi saat tiket dibuat atau diperbarui.',
			endpoint: '/api/v1/triggers',
			mode: 'list',
			canCreate: 'trigger',
			canEdit: true,
			canToggleActive: true,
			canDelete: true
		},
		'public-links': {
			title: 'Public Links',
			description: 'Tautan cepat yang ditampilkan pada halaman publik/login.',
			endpoint: '/api/v1/public_links',
			mode: 'list',
			canCreate: 'public_link',
			canEdit: true,
			canDelete: true
		},
		webhooks: {
			title: 'Webhooks',
			description: 'Integrasi pengiriman payload HTTP otomatis ke layanan eksternal.',
			endpoint: '/api/v1/webhooks',
			mode: 'list',
			canCreate: 'webhook',
			canEdit: true,
			canToggleActive: true,
			canDelete: true
		},
		schedulers: {
			title: 'Scheduler',
			description: 'Tugas terjadwal otomatis untuk memproses tiket secara berkala.',
			endpoint: '/api/v1/jobs',
			mode: 'list',
			canCreate: 'job',
			canEdit: true,
			canToggleActive: true,
			canDelete: true
		},

		// Channels
		web: {
			title: 'Web & Form',
			description: 'Pengaturan portal web pelanggan dan formulir pengajuan tiket.',
			endpoint: '/api/v1/settings',
			mode: 'settings',
			areas: ['Web::Base', 'CustomerWeb::Base', 'Form::Base', 'Form::SpamProtection']
		},

		// Settings
		'system-settings': {
			title: 'System Settings',
			description: 'Konfigurasi domain (FQDN), protokol HTTP/HTTPS, jaringan, dan penyimpanan.',
			endpoint: '/api/v1/settings',
			mode: 'settings',
			areas: ['System::Base', 'System::Network', 'System::Storage', 'System::Services', 'System::UI']
		},
		security: {
			title: 'Security',
			description: 'Kebijakan kata sandi, batas percobaan login, sesi, dan autentikasi 2FA.',
			endpoint: '/api/v1/settings',
			mode: 'settings',
			areas: [
				'Security::Base',
				'Security::Password',
				'Security::Authentication',
				'Security::TwoFactorAuthentication'
			]
		},
		'ticket-settings': {
			title: 'Ticket Settings',
			description: 'Format nomor tiket, awalan (Ticket Hook), dan perilaku otomatis tiket.',
			endpoint: '/api/v1/settings',
			mode: 'settings',
			areas: ['Ticket::Base', 'Ticket::Core', 'Ticket::Number']
		},

		// System
		api: {
			title: 'API & Tokens',
			description: 'Pengaturan izin akses REST API berbasis Token dan Password.',
			endpoint: '/api/v1/settings',
			mode: 'settings',
			areas: ['API::Base']
		},
		maintenance: {
			title: 'Maintenance Mode',
			description: 'Aktifkan mode pemeliharaan dan pesan pengumuman pada halaman login.',
			endpoint: '/api/v1/settings',
			mode: 'settings',
			settingNames: ['maintenance_mode', 'maintenance_login', 'maintenance_login_message']
		},
		monitoring: {
			title: 'Monitoring',
			description: 'Status kesehatan layanan backend dan antrean background job.',
			endpoint: '/api/v1/monitoring/health_check',
			mode: 'kv'
		},
		sessions: {
			title: 'Active Sessions',
			description: 'Daftar sesi pengguna yang sedang login (berguna untuk memutus sesi menggantung).',
			endpoint: '/api/v1/sessions',
			mode: 'list',
			canDelete: true
		},
		version: {
			title: 'Version',
			description: 'Informasi versi mesin backend Zammad yang sedang berjalan.',
			endpoint: '/api/v1/version',
			mode: 'kv'
		}
	};

	const sectionKey = $derived(page.params.section ?? '');
	const config = $derived(sectionConfigs[sectionKey]);

	let items = $state<Array<Record<string, unknown>>>([]);
	let kvData = $state<Record<string, unknown> | null>(null);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);
	let search = $state('');
	let restartingJobs = $state(false);

	// Lookups for Condition & Perform builders (Overviews, Macros, Triggers, Scheduler)
	let statesLookup = $state<ZammadLookupItem[]>([]);
	let prioritiesLookup = $state<ZammadLookupItem[]>([]);
	let groupsLookup = $state<ZammadLookupItem[]>([]);
	let rolesLookup = $state<ZammadLookupItem[]>([]);

	// Create Modal State
	let showCreate = $state(false);
	let creating = $state(false);
	let formName = $state('');
	let formExtra1 = $state('');
	let formExtra2 = $state('');

	// Builder fields for Overview / Macro / Trigger / Scheduler
	let condAction = $state<'create' | 'update'>('create');
	let condStateIds = $state<number[]>([1, 2]);
	let condGroupId = $state('');
	let condOwnerMode = $state<'any' | 'current_user' | 'unassigned'>('any');

	let perfStateId = $state('');
	let perfPriorityId = $state('');
	let perfGroupId = $state('');
	let perfAddTag = $state('');
	let perfEmailRecipient = $state('article_last_sender');
	let perfEmailSubject = $state('Pembaruan Tiket #{ticket.title}');
	let perfEmailBody = $state('');

	// Edit Modal State
	let editingItem = $state<Record<string, unknown> | null>(null);
	let savingEdit = $state(false);
	let editTitleOrName = $state('');
	let editTitleField = $state<'name' | 'title'>('name');
	let editNote = $state('');
	let editKeywords = $state('');
	let editContent = $state('');
	let editLinkOrEndpoint = $state('');
	let editLinkField = $state<'link' | 'endpoint'>('link');
	let editTimezone = $state('Asia/Jakarta');
	let editActive = $state(true);

	async function ensureBuilderLookups() {
		if (statesLookup.length > 0) return;
		const [st, pr, gr, rl] = await Promise.all([
			api.get<ZammadLookupItem[]>('/api/v1/ticket_states').catch(() => []),
			api.get<ZammadLookupItem[]>('/api/v1/ticket_priorities').catch(() => []),
			api.get<ZammadLookupItem[]>('/api/v1/groups').catch(() => []),
			api.get<ZammadLookupItem[]>('/api/v1/roles').catch(() => [])
		]);
		statesLookup = (st ?? []).filter((x) => x.active !== false);
		prioritiesLookup = (pr ?? []).filter((x) => x.active !== false);
		groupsLookup = (gr ?? []).filter((x) => x.active !== false);
		rolesLookup = (rl ?? []).filter((x) => x.active !== false);
	}

	async function loadSection(cfg: SectionConfig | undefined) {
		if (!cfg) {
			items = [];
			kvData = null;
			loading = false;
			errorMessage = 'Halaman pengaturan tidak ditemukan.';
			return;
		}
		loading = true;
		errorMessage = null;
		try {
			const res = await api.get<unknown>(cfg.endpoint);
			if (cfg.mode === 'kv') {
				kvData =
					res && typeof res === 'object' && !Array.isArray(res)
						? (res as Record<string, unknown>)
						: { value: res };
				items = [];
			} else if (cfg.mode === 'settings' && Array.isArray(res)) {
				const all = res as Array<Record<string, unknown>>;
				items = all.filter((s) => {
					if (Boolean(s.frontend) === false && !cfg.settingNames?.includes(String(s.name ?? ''))) {
						// Still allow standard admin settings even when frontend:false
					}
					const name = String(s.name ?? '');
					const area = String(s.area ?? '');
					if (cfg.settingNames && cfg.settingNames.includes(name)) return true;
					if (cfg.areas && cfg.areas.some((prefix) => area === prefix || area.startsWith(`${prefix}::`))) {
						return true;
					}
					return !cfg.areas && !cfg.settingNames;
				});
				kvData = null;
			} else if (Array.isArray(res)) {
				items = res as Array<Record<string, unknown>>;
				kvData = null;
			} else if (res && typeof res === 'object') {
				const obj = res as Record<string, unknown>;
				if (Array.isArray(obj.sessions)) {
					// Enrich /api/v1/sessions with User info from assets.User
					const assets = (obj.assets as { User?: Record<string, Record<string, unknown>> }) ?? {};
					const userMap = assets.User ?? {};
					items = (obj.sessions as Array<Record<string, unknown>>).map((sess) => {
						const data = (sess.data as Record<string, unknown>) ?? {};
						const uid = String(data.user_id ?? sess.user_id ?? '');
						const u = userMap[uid];
						const userName = u
							? [u.firstname, u.lastname].filter(Boolean).join(' ').trim() ||
								String(u.email ?? u.login ?? `User #${uid}`)
							: `User #${uid}`;
						const meta = (sess.frontend as Record<string, unknown>) ?? {};
						const detailParts = [
							u?.email ? String(u.email) : '',
							meta.ip ? `IP: ${meta.ip}` : '',
							sess.updated_at ? `Aktif: ${new Date(String(sess.updated_at)).toLocaleString('id-ID')}` : ''
						].filter(Boolean);
						return {
							...sess,
							title: userName,
							description: detailParts.join(' • ')
						};
					});
				} else if (Array.isArray(obj.accounts)) items = obj.accounts as Array<Record<string, unknown>>;
				else if (Array.isArray(obj.channel)) items = obj.channel as Array<Record<string, unknown>>;
				else if (Array.isArray(obj.items)) items = obj.items as Array<Record<string, unknown>>;
				else if (Array.isArray(obj.records)) items = obj.records as Array<Record<string, unknown>>;
				else items = [];
				kvData = null;
			} else {
				items = [];
				kvData = null;
			}
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat data.';
			items = [];
			kvData = null;
		} finally {
			loading = false;
		}
	}

	$effect(() => {
		const cfg = config;
		search = '';
		showCreate = false;
		editingItem = null;
		void loadSection(cfg);
	});

	const filteredItems = $derived.by(() => {
		const q = search.trim().toLowerCase();
		if (!q) return items;
		return items.filter((item) => JSON.stringify(item).toLowerCase().includes(q));
	});

	async function openCreateModal() {
		formName = '';
		formExtra1 = '';
		formExtra2 = '';
		condAction = 'create';
		condStateIds = [1, 2];
		condGroupId = '';
		condOwnerMode = 'any';
		perfStateId = '';
		perfPriorityId = '';
		perfGroupId = '';
		perfAddTag = '';
		perfEmailBody = '';
		errorMessage = null;
		if (
			config?.canCreate &&
			['overview', 'macro', 'trigger', 'job'].includes(config.canCreate)
		) {
			await ensureBuilderLookups();
			if (statesLookup.length > 0) {
				condStateIds = statesLookup
					.filter((s) => ['new', 'open'].includes(s.name.toLowerCase()))
					.map((s) => s.id);
				if (condStateIds.length === 0) condStateIds = [statesLookup[0].id];
			}
		}
		showCreate = true;
	}

	function toggleCondState(id: number) {
		if (condStateIds.includes(id)) {
			if (condStateIds.length > 1) condStateIds = condStateIds.filter((x) => x !== id);
		} else {
			condStateIds = [...condStateIds, id];
		}
	}

	function openEditModal(item: Record<string, unknown>) {
		editingItem = item;
		editTitleField = 'title' in item && !('name' in item) ? 'title' : 'name';
		editTitleOrName = String(item[editTitleField] ?? item.name ?? item.title ?? '');
		editNote = String(item.note ?? '');
		editKeywords = String(item.keywords ?? '');
		editContent = String(item.content ?? '');
		editLinkField = 'endpoint' in item ? 'endpoint' : 'link';
		editLinkOrEndpoint = String(item[editLinkField] ?? '');
		editTimezone = String(item.timezone ?? 'Asia/Jakarta');
		editActive = 'active' in item ? Boolean(item.active) : true;
		errorMessage = null;
	}

	async function handleSaveEdit(event: SubmitEvent) {
		event.preventDefault();
		if (!config || !editingItem) return;

		savingEdit = true;
		errorMessage = null;
		try {
			if (config.endpoint === '/api/v1/tag_list') {
				await api.put(`/api/v1/tag_list/${editingItem.id}`, { name: editTitleOrName.trim() });
			} else {
				const payload: Record<string, unknown> = {};
				if (editTitleField in editingItem) payload[editTitleField] = editTitleOrName.trim();
				if ('note' in editingItem) payload.note = editNote.trim();
				if ('keywords' in editingItem) payload.keywords = editKeywords.trim();
				if ('content' in editingItem) payload.content = editContent;
				if ('link' in editingItem && config.endpoint !== '/api/v1/overviews') {
					payload.link = editLinkOrEndpoint.trim();
				}
				if ('endpoint' in editingItem) payload.endpoint = editLinkOrEndpoint.trim();
				if ('timezone' in editingItem) payload.timezone = editTimezone.trim();
				if ('active' in editingItem) payload.active = editActive;

				await api.put(`${config.endpoint}/${editingItem.id}`, payload);
			}
			editingItem = null;
			toast.success('Perubahan berhasil disimpan.');
			await loadSection(config);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan perubahan.';
		} finally {
			savingEdit = false;
		}
	}

	async function saveSetting(setting: Record<string, unknown>) {
		errorMessage = null;
		try {
			await api.put(`/api/v1/settings/${setting.id}`, {
				state_current: {
					value:
						setting.state_current && typeof setting.state_current === 'object'
							? (setting.state_current as Record<string, unknown>).value
							: setting.state_current
				}
			});
			toast.success(`Pengaturan "${setting.title ?? setting.name}" berhasil disimpan.`);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan pengaturan.';
		}
	}

	async function toggleActive(item: Record<string, unknown>) {
		if (!config) return;
		try {
			await api.put(`${config.endpoint}/${item.id}`, { active: !item.active });
			item.active = !item.active;
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengubah status.';
		}
	}

	async function deleteItem(item: Record<string, unknown>) {
		if (!config) return;
		try {
			await api.delete(`${config.endpoint}/${item.id}`);
			items = items.filter((i) => i.id !== item.id);
			toast.success(
				sectionKey === 'sessions' ? 'Sesi pengguna berhasil diputuskan.' : 'Item berhasil dihapus.'
			);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menghapus item.';
		}
	}

	function buildPerformObject(): Record<string, unknown> {
		const perform: Record<string, unknown> = {};
		if (perfStateId) perform['ticket.state_id'] = { value: Number(perfStateId) };
		if (perfPriorityId) perform['ticket.priority_id'] = { value: Number(perfPriorityId) };
		if (perfGroupId) perform['ticket.group_id'] = { value: Number(perfGroupId) };
		if (perfAddTag.trim()) {
			perform['ticket.tags'] = { operator: 'add', value: perfAddTag.trim() };
		}
		if (perfEmailBody.trim()) {
			perform['notification.email'] = {
				recipient: perfEmailRecipient,
				subject: perfEmailSubject.trim() || 'Notifikasi Tiket',
				body: perfEmailBody.trim()
			};
		}
		return perform;
	}

	async function handleCreate(event: SubmitEvent) {
		event.preventDefault();
		if (!config?.canCreate || !formName.trim()) return;
		creating = true;
		errorMessage = null;
		try {
			if (config.canCreate === 'tag') {
				await api.post('/api/v1/tag_list', { name: formName.trim() });
			} else if (config.canCreate === 'text_module') {
				await api.post(config.endpoint, {
					name: formName.trim(),
					keywords: formExtra1.trim(),
					content: formExtra2.trim(),
					active: true
				});
			} else if (config.canCreate === 'public_link') {
				await api.post(config.endpoint, {
					title: formName.trim(),
					link: formExtra1.trim(),
					screen: ['login'],
					new_tab: true
				});
			} else if (config.canCreate === 'webhook') {
				await api.post(config.endpoint, {
					name: formName.trim(),
					endpoint: formExtra1.trim(),
					ssl_verify: true,
					active: true
				});
			} else if (config.canCreate === 'overview') {
				const condition: Record<string, unknown> = {
					'ticket.state_id': { operator: 'is', value: condStateIds }
				};
				if (condGroupId) {
					condition['ticket.group_id'] = { operator: 'is', value: Number(condGroupId) };
				}
				if (condOwnerMode === 'current_user') {
					condition['ticket.owner_id'] = { operator: 'is', pre_condition: 'current_user.id' };
				} else if (condOwnerMode === 'unassigned') {
					condition['ticket.owner_id'] = { operator: 'is', pre_condition: 'not_set' };
				}
				const staffRoleIds = rolesLookup
					.filter((r) => ['admin', 'agent'].includes(r.name.toLowerCase()))
					.map((r) => r.id);
				const slugLink =
					formName
						.trim()
						.toLowerCase()
						.replace(/[^a-z0-9]+/g, '_')
						.replace(/^_|_$/g, '') || `overview_${Date.now()}`;

				await api.post(config.endpoint, {
					name: formName.trim(),
					link: slugLink,
					prio: 1100,
					role_ids: staffRoleIds.length > 0 ? staffRoleIds : [1, 2],
					condition,
					order: { by: 'created_at', direction: 'DESC' },
					view: {
						d: ['title', 'customer', 'group', 'created_at'],
						s: ['title', 'customer', 'group', 'created_at'],
						m: ['number', 'title', 'customer', 'group', 'created_at'],
						view_mode_default: 's'
					},
					active: true
				});
			} else if (config.canCreate === 'macro') {
				const perform = buildPerformObject();
				if (Object.keys(perform).length === 0) {
					errorMessage = 'Pilih minimal satu aksi perubahan (Status, Prioritas, Group, atau Tag).';
					creating = false;
					return;
				}
				await api.post(config.endpoint, {
					name: formName.trim(),
					note: formExtra1.trim(),
					perform,
					active: true
				});
			} else if (config.canCreate === 'trigger' || config.canCreate === 'job') {
				const condition: Record<string, unknown> = {
					'ticket.state_id': { operator: 'is', value: condStateIds }
				};
				if (config.canCreate === 'trigger') {
					condition['ticket.action'] = { operator: 'is', value: condAction };
				}
				if (condGroupId) {
					condition['ticket.group_id'] = { operator: 'is', value: Number(condGroupId) };
				}

				const perform = buildPerformObject();
				if (Object.keys(perform).length === 0) {
					errorMessage = 'Pilih minimal satu aksi otomatisasi (ubah Status/Prioritas/Tag atau Email).';
					creating = false;
					return;
				}

				const payload: Record<string, unknown> = {
					name: formName.trim(),
					note: formExtra1.trim(),
					condition,
					perform,
					active: true
				};
				if (config.canCreate === 'trigger') {
					payload.activator = 'action';
				} else {
					payload.timeplan = {
						days: { Mon: true, Tue: true, Wed: true, Thu: true, Fri: true, Sat: true, Sun: true },
						hours: { '0': true, '6': true, '12': true, '18': true },
						minutes: { '0': true }
					};
				}
				await api.post(config.endpoint, payload);
			}

			showCreate = false;
			toast.success('Data berhasil ditambahkan.');
			await loadSection(config);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menambah data.';
		} finally {
			creating = false;
		}
	}

	async function restartFailedJobs() {
		restartingJobs = true;
		errorMessage = null;
		try {
			await api.post('/api/v1/monitoring/restart_failed_jobs', {});
			toast.success('Background jobs yang gagal berhasil dijalankan ulang.');
			await loadSection(config);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal me-restart failed jobs.';
		} finally {
			restartingJobs = false;
		}
	}

	function displayName(item: Record<string, unknown>): string {
		return String(
			item.title ?? item.name ?? item.email ?? item.user_id ?? item.object ?? item.id ?? 'Item'
		);
	}

	function displayDetail(item: Record<string, unknown>): string {
		if ('count' in item && sectionKey === 'tags') {
			return `Digunakan pada ${item.count ?? 0} objek/tiket`;
		}
		if ('timezone' in item && sectionKey === 'calendars') {
			return `Timezone: ${item.timezone}${item.default ? ' (Default)' : ''}`;
		}
		return String(
			item.description ??
				item.note ??
				item.keywords ??
				item.endpoint ??
				item.link ??
				item.area ??
				''
		);
	}

	function getSettingValue(item: Record<string, unknown>): unknown {
		const sc = item.state_current;
		if (sc && typeof sc === 'object' && 'value' in sc) {
			return (sc as Record<string, unknown>).value;
		}
		return sc;
	}

	function setSettingValue(item: Record<string, unknown>, val: unknown) {
		item.state_current = { value: val };
	}

	function getSettingSelectOptions(
		item: Record<string, unknown>
	): Array<{ value: string; name: string }> | null {
		const opts = item.options as
			| {
					form?: Array<{
						options?: Record<string, string> | Array<{ value: string; name: string }>;
					}>;
			  }
			| undefined;
		const raw = opts?.form?.[0]?.options;
		if (!raw) return null;
		if (Array.isArray(raw)) return raw;
		return Object.entries(raw).map(([value, name]) => ({ value, name }));
	}
</script>

<svelte:head>
	<title>{config ? config.title : 'Pengaturan'} — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-4">
	<div class="flex flex-col gap-3 @2xl:flex-row @2xl:items-center @2xl:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-xl font-bold tracking-tight">{config?.title ?? (i18n.locale === 'id' ? 'Pengaturan' : 'Settings')}</h2>
			<p class="text-sm text-muted-foreground">
				{i18n.locale === 'id'
					? (config?.description ?? '')
					: (sectionDescriptionsEn[sectionKey] ?? config?.description ?? '')}
			</p>
		</div>
		<div class="flex shrink-0 flex-wrap items-center gap-2">
			{#if config?.mode !== 'kv'}
				<div class="relative w-full @sm:w-52">
					<Search class="absolute top-2.5 left-3 size-4 text-muted-foreground" />
					<Input type="text" bind:value={search} placeholder={i18n.locale === 'id' ? 'Cari...' : 'Search...'} class="pl-9" />
				</div>
			{/if}
			{#if sectionKey === 'monitoring'}
				<Button
					variant="outline"
					size="sm"
					class="shrink-0 whitespace-nowrap"
					onclick={restartFailedJobs}
					disabled={restartingJobs || loading}
				>
					<RotateCcw class="mr-2 size-3.5 {restartingJobs ? 'animate-spin' : ''}" />
					Restart Failed Jobs
				</Button>
			{/if}
			<Button variant="outline" size="sm" class="shrink-0 whitespace-nowrap" onclick={() => loadSection(config)} disabled={loading}>
				<RefreshCw class="mr-2 size-3.5 {loading ? 'animate-spin' : ''}" />
				Refresh
			</Button>
			{#if config?.canCreate}
				<Button size="sm" class="shrink-0 whitespace-nowrap" onclick={openCreateModal}>
					<Plus class="mr-2 size-4" />
					{i18n.locale === 'id' ? 'Tambah' : 'Add'}
				</Button>
			{/if}
		</div>
	</div>

	{#if errorMessage}
		<div class="flex items-center gap-2 rounded-md border border-destructive/30 bg-destructive/10 p-3 text-sm text-destructive">
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	{#if loading}
		<Card.Root>
			<Card.Content class="space-y-3 pt-6">
				{#each [1, 2, 3, 4] as r (r)}
					<Skeleton class="h-8 w-full" />
				{/each}
			</Card.Content>
		</Card.Root>
	{:else if config?.mode === 'kv' && kvData}
		<Card.Root class="animate-brisk-fade-up">
			<Card.Content class="divide-y pt-6">
				{#each Object.entries(kvData) as [k, v] (k)}
					<div class="flex flex-col gap-1 py-2.5 @lg:flex-row @lg:items-center @lg:justify-between">
						<span class="text-sm font-medium capitalize">{k.replaceAll('_', ' ')}</span>
						{#if k === 'healthy' && typeof v === 'boolean'}
							<Badge variant={v ? 'default' : 'destructive'}>
								{v ? 'Healthy (Normal)' : (i18n.locale === 'id' ? 'Gangguan Terdeteksi' : 'Issue Detected')}
							</Badge>
						{:else}
							<span class="max-w-lg break-all font-mono text-xs text-muted-foreground">
								{typeof v === 'object' ? JSON.stringify(v) : String(v)}
							</span>
						{/if}
					</div>
				{/each}
			</Card.Content>
		</Card.Root>
	{:else if config?.mode === 'settings'}
		<div class="animate-brisk-fade-up space-y-3">
			{#if filteredItems.length === 0}
				<Card.Root>
					<Card.Content class="py-10 text-center text-sm text-muted-foreground">
						{i18n.locale === 'id' ? 'Tidak ada pengaturan yang cocok.' : 'No matching settings found.'}
					</Card.Content>
				</Card.Root>
			{:else}
				{#each filteredItems as setting (setting.id)}
					{@const val = getSettingValue(setting)}
					{@const selectOpts = getSettingSelectOptions(setting)}
					<Card.Root>
						<Card.Content class="flex flex-col gap-3 pt-5 @2xl:flex-row @2xl:items-center @2xl:justify-between">
							<div class="min-w-0 flex-1 space-y-0.5">
								<div class="text-sm font-medium">{setting.title ?? setting.name}</div>
								{#if setting.description}
									<p class="text-xs text-muted-foreground">{setting.description}</p>
								{/if}
							</div>
							<div class="flex shrink-0 flex-wrap items-center gap-2">
								{#if typeof val === 'boolean'}
									<Button
										variant={val ? 'default' : 'outline'}
										size="sm"
										class="shrink-0 whitespace-nowrap"
										onclick={() => {
											setSettingValue(setting, !val);
											void saveSetting(setting);
										}}
									>
										{val ? (i18n.locale === 'id' ? 'Aktif' : 'Active') : (i18n.locale === 'id' ? 'Nonaktif' : 'Inactive')}
									</Button>
								{:else if selectOpts && selectOpts.length > 0}
									<select
										value={val == null ? '' : String(val)}
										onchange={(e) => {
											setSettingValue(setting, e.currentTarget.value);
											void saveSetting(setting);
										}}
										class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm @sm:w-56"
									>
										{#each selectOpts as opt (opt.value)}
											<option value={opt.value}>{opt.name}</option>
										{/each}
									</select>
								{:else if typeof val === 'object' && val !== null}
									<span class="max-w-xs truncate rounded bg-muted px-2.5 py-1 font-mono text-xs text-muted-foreground">
										{JSON.stringify(val)}
									</span>
								{:else if typeof val === 'number'}
									<Input
										type="number"
										value={String(val)}
										oninput={(e) => setSettingValue(setting, Number(e.currentTarget.value))}
										class="w-36"
									/>
									<Button size="sm" variant="outline" class="shrink-0 whitespace-nowrap" onclick={() => saveSetting(setting)}>
										<Save class="mr-1.5 size-3.5" />
										{i18n.locale === 'id' ? 'Simpan' : 'Save'}
									</Button>
								{:else}
									<Input
										type="text"
										value={val == null ? '' : String(val)}
										oninput={(e) => setSettingValue(setting, e.currentTarget.value)}
										class="w-full @sm:w-56"
									/>
									<Button size="sm" variant="outline" class="shrink-0 whitespace-nowrap" onclick={() => saveSetting(setting)}>
										<Save class="mr-1.5 size-3.5" />
										{i18n.locale === 'id' ? 'Simpan' : 'Save'}
									</Button>
								{/if}
							</div>
						</Card.Content>
					</Card.Root>
				{/each}
			{/if}
		</div>
	{:else}
		<Card.Root class="animate-brisk-fade-up">
			<Card.Content class="pt-6">
				<div class="overflow-x-auto">
					<table class="w-full min-w-[520px] text-left text-sm">
						<thead class="border-b text-xs text-muted-foreground uppercase">
							<tr>
								<th class="py-2 pr-4">{sectionKey === 'sessions' ? (i18n.locale === 'id' ? 'Pengguna' : 'User') : (i18n.locale === 'id' ? 'Nama' : 'Name')}</th>
								<th class="py-2 pr-4">{sectionKey === 'sessions' ? (i18n.locale === 'id' ? 'Info Sesi' : 'Session Info') : (i18n.locale === 'id' ? 'Keterangan' : 'Description')}</th>
								<th class="py-2 pr-4">Status</th>
								{#if config?.canEdit || config?.canToggleActive || config?.canDelete}
									<th class="py-2 text-right">{i18n.locale === 'id' ? 'Aksi' : 'Actions'}</th>
								{/if}
							</tr>
						</thead>
						<tbody class="divide-y">
							{#if filteredItems.length === 0}
								<tr>
									<td colspan="4" class="py-8 text-center text-muted-foreground">{i18n.locale === 'id' ? 'Belum ada data.' : 'No data yet.'}</td>
								</tr>
							{:else}
								{#each filteredItems as item, idx (item.id ?? idx)}
									<tr class="hover:bg-muted/40">
										<td class="py-2.5 pr-4 font-medium">{displayName(item)}</td>
										<td class="max-w-md truncate py-2.5 pr-4 text-xs text-muted-foreground">
											{displayDetail(item) || '-'}
										</td>
										<td class="py-2.5 pr-4 whitespace-nowrap">
											{#if 'active' in item}
												<Badge variant={item.active ? 'default' : 'outline'}>
													{item.active ? (i18n.locale === 'id' ? 'Aktif' : 'Active') : (i18n.locale === 'id' ? 'Nonaktif' : 'Inactive')}
												</Badge>
											{:else if sectionKey === 'sessions'}
												<Badge variant="default">Online</Badge>
											{:else}
												<Badge variant="secondary">{i18n.locale === 'id' ? 'Tersedia' : 'Available'}</Badge>
											{/if}
										</td>
										{#if config?.canEdit || config?.canToggleActive || config?.canDelete}
											<td class="py-2.5 text-right whitespace-nowrap">
												<div class="flex shrink-0 justify-end gap-1.5">
													{#if config?.canEdit && item.id}
														<Button variant="outline" size="sm" onclick={() => openEditModal(item)}>
															<Pencil class="mr-1.5 size-3.5" />
															Edit
														</Button>
													{/if}
													{#if config?.canToggleActive && 'active' in item}
														<Button variant="outline" size="sm" onclick={() => toggleActive(item)}>
															{item.active ? (i18n.locale === 'id' ? 'Nonaktifkan' : 'Deactivate') : (i18n.locale === 'id' ? 'Aktifkan' : 'Activate')}
														</Button>
													{/if}
													{#if config?.canDelete && item.id}
														<Button
															variant="ghost"
															size="icon"
															onclick={() => deleteItem(item)}
															title={sectionKey === 'sessions' ? 'Putuskan Sesi' : 'Hapus'}
															aria-label={i18n.locale === 'id' ? 'Hapus' : 'Delete'}
														>
															<Trash2 class="size-4 text-destructive" />
														</Button>
													{/if}
												</div>
											</td>
										{/if}
									</tr>
								{/each}
							{/if}
						</tbody>
					</table>
				</div>
			</Card.Content>
		</Card.Root>
	{/if}
</div>

{#if showCreate && config?.canCreate}
	<div class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
		<Card.Root class="max-h-[90vh] w-full max-w-lg overflow-y-auto">
			<Card.Header class="flex flex-row items-center justify-between">
				<Card.Title>{i18n.locale === 'id' ? 'Tambah' : 'Add'} {config.title}</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (showCreate = false)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleCreate} class="space-y-3">
					<div class="space-y-1">
						<Label for="c-name">
							{config.canCreate === 'public_link'
								? 'Judul Tautan'
								: config.canCreate === 'tag'
									? 'Nama Tag'
									: 'Nama'}
						</Label>
						<Input id="c-name" bind:value={formName} required />
					</div>

					{#if config.canCreate === 'text_module'}
						<div class="space-y-1">
							<Label for="c-e1">Keywords</Label>
							<Input id="c-e1" bind:value={formExtra1} placeholder="salam, pembuka" />
						</div>
						<div class="space-y-1">
							<Label for="c-e2">Isi Teks</Label>
							<textarea
								id="c-e2"
								bind:value={formExtra2}
								rows="4"
								required
								class="flex w-full rounded-md border border-input bg-background px-3 py-2 text-sm"
							></textarea>
						</div>
					{:else if config.canCreate === 'public_link' || config.canCreate === 'webhook'}
						<div class="space-y-1">
							<Label for="c-e1">URL / Endpoint</Label>
							<Input id="c-e1" type="url" bind:value={formExtra1} required placeholder="https://..." />
						</div>
					{:else if ['overview', 'macro', 'trigger', 'job'].includes(config.canCreate)}
						{#if config.canCreate !== 'overview'}
							<div class="space-y-1">
								<Label for="c-note">{i18n.locale === 'id' ? 'Catatan / Deskripsi' : 'Note / Description'}</Label>
								<Input id="c-note" bind:value={formExtra1} placeholder="Deskripsi singkat..." />
							</div>
						{/if}

						{#if config.canCreate !== 'macro'}
							<div class="space-y-2.5 rounded-lg border bg-muted/30 p-3">
								<div class="text-xs font-semibold tracking-wide text-muted-foreground uppercase">
									Kondisi Tiket (Condition)
								</div>

								{#if config.canCreate === 'trigger'}
									<div class="space-y-1">
										<Label for="c-act">Saat Kejadian</Label>
										<select
											id="c-act"
											bind:value={condAction}
											class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
										>
											<option value="create">Tiket Dibuat (Create)</option>
											<option value="update">Tiket Diperbarui (Update)</option>
										</select>
									</div>
								{/if}

								<div class="space-y-1">
									<Label>Status Tiket</Label>
									<div class="flex flex-wrap gap-1.5">
										{#each statesLookup as st (st.id)}
											<button
												type="button"
												onclick={() => toggleCondState(st.id)}
												class="rounded-md border px-2.5 py-1 text-xs font-medium transition-colors {condStateIds.includes(
													st.id
												)
													? 'border-primary bg-primary text-primary-foreground'
													: 'bg-background text-muted-foreground hover:bg-muted'}"
											>
												{st.name}
											</button>
										{/each}
									</div>
								</div>

								<div class="grid gap-2 sm:grid-cols-2">
									<div class="space-y-1">
										<Label for="c-grp">Filter Group (Opsional)</Label>
										<select
											id="c-grp"
											bind:value={condGroupId}
											class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
										>
											<option value="">Semua Group</option>
											{#each groupsLookup as g (g.id)}
												<option value={String(g.id)}>{g.name}</option>
											{/each}
										</select>
									</div>

									{#if config.canCreate === 'overview'}
										<div class="space-y-1">
											<Label for="c-own">Pemilik Tiket</Label>
											<select
												id="c-own"
												bind:value={condOwnerMode}
												class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
											>
												<option value="any">Semua Pemilik</option>
												<option value="current_user">Ditugaskan ke Saya</option>
												<option value="unassigned">Belum Ditugaskan</option>
											</select>
										</div>
									{/if}
								</div>
							</div>
						{/if}

						{#if config.canCreate !== 'overview'}
							<div class="space-y-2.5 rounded-lg border bg-muted/30 p-3">
								<div class="text-xs font-semibold tracking-wide text-muted-foreground uppercase">
									Aksi Otomatis (Perform)
								</div>
								<div class="grid gap-2 sm:grid-cols-3">
									<div class="space-y-1">
										<Label for="p-st">Ubah Status</Label>
										<select
											id="p-st"
											bind:value={perfStateId}
											class="flex h-9 w-full rounded-md border border-input bg-background px-2 py-1 text-sm"
										>
											<option value="">(Tidak diubah)</option>
											{#each statesLookup as st (st.id)}
												<option value={String(st.id)}>{st.name}</option>
											{/each}
										</select>
									</div>
									<div class="space-y-1">
										<Label for="p-pr">Ubah Prioritas</Label>
										<select
											id="p-pr"
											bind:value={perfPriorityId}
											class="flex h-9 w-full rounded-md border border-input bg-background px-2 py-1 text-sm"
										>
											<option value="">(Tidak diubah)</option>
											{#each prioritiesLookup as pr (pr.id)}
												<option value={String(pr.id)}>{pr.name}</option>
											{/each}
										</select>
									</div>
									<div class="space-y-1">
										<Label for="p-gr">Pindah Group</Label>
										<select
											id="p-gr"
											bind:value={perfGroupId}
											class="flex h-9 w-full rounded-md border border-input bg-background px-2 py-1 text-sm"
										>
											<option value="">(Tidak diubah)</option>
											{#each groupsLookup as g (g.id)}
												<option value={String(g.id)}>{g.name}</option>
											{/each}
										</select>
									</div>
								</div>

								<div class="space-y-1">
									<Label for="p-tag">Tambahkan Tag (Opsional)</Label>
									<Input id="p-tag" bind:value={perfAddTag} placeholder="contoh: eskalasi, vip" />
								</div>

								{#if config.canCreate === 'trigger'}
									<div class="space-y-1 pt-1">
										<Label for="p-em-body">Kirim Notifikasi Email Otomatis (Opsional)</Label>
										<Input
											id="p-em-sub"
											bind:value={perfEmailSubject}
											placeholder="Subjek email..."
											class="mb-1.5"
										/>
										<textarea
											id="p-em-body"
											bind:value={perfEmailBody}
											rows="2"
											placeholder="Isi pesan email otomatis (kosongkan jika tidak mengirim email)..."
											class="flex w-full rounded-md border border-input bg-background px-3 py-2 text-sm"
										></textarea>
									</div>
								{/if}
							</div>
						{/if}
					{/if}

					<div class="flex justify-end gap-2 pt-2">
						<Button type="button" variant="outline" onclick={() => (showCreate = false)}>{i18n.locale === 'id' ? 'Batal' : 'Cancel'}</Button>
						<Button type="submit" disabled={creating}>{creating ? 'Menyimpan...' : 'Simpan'}</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>
	</div>
{/if}

{#if editingItem && config}
	<div class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
		<Card.Root class="w-full max-w-md">
			<Card.Header class="flex flex-row items-center justify-between">
				<Card.Title>Edit {config.title}</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (editingItem = null)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleSaveEdit} class="space-y-3">
					{#if 'name' in editingItem || 'title' in editingItem}
						<div class="space-y-1">
							<Label for="ed-name">{editTitleField === 'title' ? 'Judul' : 'Nama'}</Label>
							<Input id="ed-name" bind:value={editTitleOrName} required disabled={savingEdit} />
						</div>
					{/if}
					{#if 'timezone' in editingItem}
						<div class="space-y-1">
							<Label for="ed-tz">Timezone Kalender</Label>
							<select
								id="ed-tz"
								bind:value={editTimezone}
								disabled={savingEdit}
								class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
							>
								<option value="Asia/Jakarta">Asia/Jakarta (WIB)</option>
								<option value="Asia/Makassar">Asia/Makassar (WITA)</option>
								<option value="Asia/Jayapura">Asia/Jayapura (WIT)</option>
								<option value="UTC">UTC</option>
							</select>
						</div>
					{/if}
					{#if 'keywords' in editingItem}
						<div class="space-y-1">
							<Label for="ed-kw">Keywords</Label>
							<Input id="ed-kw" bind:value={editKeywords} disabled={savingEdit} />
						</div>
					{/if}
					{#if 'content' in editingItem}
						<div class="space-y-1">
							<Label for="ed-ct">Isi Teks</Label>
							<textarea
								id="ed-ct"
								bind:value={editContent}
								rows="4"
								disabled={savingEdit}
								class="flex w-full rounded-md border border-input bg-background px-3 py-2 text-sm"
							></textarea>
						</div>
					{/if}
					{#if ('link' in editingItem && config.endpoint !== '/api/v1/overviews') || 'endpoint' in editingItem}
						<div class="space-y-1">
							<Label for="ed-url">URL / Endpoint</Label>
							<Input id="ed-url" type="url" bind:value={editLinkOrEndpoint} disabled={savingEdit} />
						</div>
					{/if}
					{#if 'note' in editingItem}
						<div class="space-y-1">
							<Label for="ed-note">{i18n.locale === 'id' ? 'Catatan' : 'Note'}</Label>
							<Input id="ed-note" bind:value={editNote} disabled={savingEdit} />
						</div>
					{/if}
					{#if 'active' in editingItem}
						<label class="flex cursor-pointer items-center gap-2 text-sm">
							<input
								type="checkbox"
								bind:checked={editActive}
								disabled={savingEdit}
								class="size-4 accent-primary"
							/>
							<span>{i18n.locale === 'id' ? 'Aktif' : 'Active'}</span>
						</label>
					{/if}
					<div class="flex justify-end gap-2 pt-2">
						<Button type="button" variant="outline" onclick={() => (editingItem = null)} disabled={savingEdit}>
							Batal
						</Button>
						<Button type="submit" disabled={savingEdit}>
							{savingEdit ? 'Menyimpan...' : 'Simpan Perubahan'}
						</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>
	</div>
{/if}
