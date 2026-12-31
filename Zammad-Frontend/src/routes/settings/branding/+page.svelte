<script lang="ts">
	import { onMount, onDestroy } from 'svelte';
	import { fade, slide } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { api, ApiError } from '#lib/api/client.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { toast } from '#lib/stores/toast.svelte.js';
	import {
		ACCENT_PRESETS,
		branding,
		DEFAULT_BRANDING,
		getLogoIconSvg,
		LOGO_ICON_PRESETS,
		type BrandingApiPayload,
		type BrandingConfig,
		type FontPreset,
		type LoginPattern,
		type LoginTheme,
		type LogoIconKey,
		type LogoShape,
		type PreloaderDuration,
		type PreloaderStyle,
		type PreloaderTheme,
		type RadiusPreset,
		type SidebarStyle,
		type SurfaceTheme
	} from '#lib/stores/branding.svelte.js';
	import { theme } from '#lib/stores/theme.svelte.js';
	import BriskLogo from '#lib/components/brand/BriskLogo.svelte';
	import BriskPreloader from '#lib/components/brand/BriskPreloader.svelte';
	import LoginBackdrop from '#lib/components/brand/LoginBackdrop.svelte';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import {
		Palette,
		Building2,
		ImagePlus,
		Sparkles,
		LayoutTemplate,
		KeyRound,
		Globe,
		Save,
		RotateCcw,
		Undo2,
		Check,
		AlertCircle,
		Trash2,
		Eye,
		EyeOff,
		ChevronUp,
		ChevronDown,
		Monitor,
		Lock,
		LoaderCircle,
		Hexagon,
		Orbit,
		Grid3x3,
		AudioWaveform,
		CircleDashed
	} from '@lucide/svelte';

	let draft = $state<BrandingConfig>({ ...branding.saved });
	let localeDefault = $state('en-us');
	let timezoneDefault = $state('Asia/Jakarta');

	let loading = $state(true);
	let saving = $state(false);
	let resetting = $state(false);
	let confirmReset = $state(false);
	let previewOpen = $state(true);
	let previewTab = $state<'workspace' | 'login' | 'preloader'>('workspace');

	let errorMessage = $state<string | null>(null);

	let logoFileInput = $state<HTMLInputElement | null>(null);
	let faviconFileInput = $state<HTMLInputElement | null>(null);

	const isDirty = $derived(JSON.stringify(draft) !== JSON.stringify(branding.saved));

	const shapeOptions: Array<{ id: LogoShape; label: string; desc: string }> = [
		{ id: 'rounded', label: 'Rounded Box', desc: 'Kotak sudut membulat' },
		{ id: 'circle', label: 'Lingkaran', desc: 'Badge bulat penuh' },
		{ id: 'hexagon', label: 'Hexagon', desc: 'Segi enam presisi' },
		{ id: 'plain', label: 'Tanpa Bingkai', desc: 'Logo transparan murni' }
	];

	const surfaceOptions: Array<{ id: SurfaceTheme; label: string; desc: string; swatch: string }> = [
		{ id: 'warm', label: 'Warm Ivory', desc: 'Putih gading hangat nyaman di mata', swatch: '#FAF9F6' },
		{ id: 'clean', label: 'Crisp White', desc: 'Putih bersih bergaya korporat modern', swatch: '#F8FAFC' },
		{ id: 'tinted', label: 'Soft Brand Tint', desc: 'Sentuhan halus dari warna aksen', swatch: 'var(--accent)' },
		{ id: 'slate', label: 'Cool Zinc', desc: 'Abu-abu netral kontras tegas', swatch: '#F4F4F5' }
	];

	const sidebarOptions: Array<{ id: SidebarStyle; label: string; desc: string }> = [
		{ id: 'match', label: 'Selaras Workspace', desc: 'Menyatu dengan warna latar utama' },
		{ id: 'white', label: 'Putih Kontras', desc: 'Panel putih bersih terpisah' },
		{ id: 'dark', label: 'Dark Charcoal', desc: 'Sidebar gelap elegan kontras tinggi' }
	];

	const radiusOptions: Array<{ id: RadiusPreset; label: string; sample: string }> = [
		{ id: 'sharp', label: 'Tegas (Sharp)', sample: 'rounded-sm' },
		{ id: 'balanced', label: 'Proporsional', sample: 'rounded-lg' },
		{ id: 'rounded', label: 'Lembut (Rounded)', sample: 'rounded-2xl' }
	];

	const fontOptions: Array<{ id: FontPreset; label: string; desc: string }> = [
		{ id: 'system', label: 'Modern System', desc: 'Seimbang, cepat & tajam' },
		{ id: 'geometric', label: 'Geometric UI', desc: 'Presisi untuk data & tabel' },
		{ id: 'humanist', label: 'Humanist Sans', desc: 'Hangat & ramah dibaca' },
		{ id: 'mono_accent', label: 'Tech Editorial', desc: 'Heading rapat bergaya engineering' }
	];

	const loginThemeOptions: Array<{ id: LoginTheme; label: string; desc: string }> = [
		{ id: 'dark', label: 'Dark Obsidian', desc: 'Kanvas gelap dramatis & fokus' },
		{ id: 'light', label: 'Light Minimal', desc: 'Terang bersih selaras permukaan' }
	];

	const loginPatternOptions: Array<{ id: LoginPattern; label: string; desc: string }> = [
		{ id: 'honeycomb', label: 'Honeycomb Wave', desc: 'Sel sarang lebah berpindah & multi-warna' },
		{ id: 'grid', label: 'Cyber Circuit Grid', desc: 'Node bergerak & sinar laser garis kisi' },
		{ id: 'dots', label: 'Living Constellation', desc: 'Partikel melayang & garis rasi dinamis' },
		{ id: 'aurora', label: 'Floating Aurora', desc: 'Pendaran cahaya orbit & partikel bokeh' }
	];

	const preloaderStyleOptions: Array<{
		id: PreloaderStyle;
		label: string;
		desc: string;
		icon: typeof Hexagon;
	}> = [
		{
			id: 'honeycomb',
			label: 'Honeycomb Cluster',
			desc: '7 sel heksagonal multi-warna',
			icon: Hexagon
		},
		{
			id: 'orbital',
			label: 'Orbital Radar',
			desc: 'Cincin orbit ganda & satelit',
			icon: Orbit
		},
		{
			id: 'pulse_grid',
			label: 'Matrix Pulse',
			desc: 'Matriks kotak 3x3 diagonal',
			icon: Grid3x3
		},
		{
			id: 'wave_bars',
			label: 'Equalizer Wave',
			desc: 'Logo mengambang & bar frekuensi',
			icon: AudioWaveform
		},
		{
			id: 'minimal',
			label: 'Precision Halo',
			desc: 'Spinner tipis minimalis bersih',
			icon: CircleDashed
		}
	];

	const preloaderThemeOptions: Array<{
		id: PreloaderTheme;
		label: string;
		swatch: string;
	}> = [
		{ id: 'dark', label: 'Dark Obsidian', swatch: '#121215' },
		{
			id: 'brand',
			label: 'Brand Aura',
			swatch: 'linear-gradient(135deg, var(--primary), #141418)'
		},
		{ id: 'light', label: 'Light Surface', swatch: '#FFFFFF' }
	];

	const preloaderDurationOptions: Array<{
		id: PreloaderDuration;
		time: string;
		tag: string;
	}> = [
		{ id: 'fast', time: '1 Detik', tag: 'Cepat' },
		{ id: 'normal', time: '2 Detik', tag: 'Standar' },
		{ id: 'dramatic', time: '3.2 Detik', tag: 'Sinematik' }
	];

	const commonTimezones = [
		'Asia/Jakarta',
		'Asia/Makassar',
		'Asia/Jayapura',
		'Asia/Singapore',
		'UTC',
		'Europe/London',
		'America/New_York'
	];

	const commonLocales = [
		{ code: 'id', label: 'Bahasa Indonesia (id)' },
		{ code: 'en-us', label: 'English — US (en-us)' },
		{ code: 'en-gb', label: 'English — UK (en-gb)' }
	];

	function showSuccess(msg: string) {
		errorMessage = null;
		toast.success(msg);
	}

	function applyDraftPreview() {
		branding.preview(draft);
	}

	function selectAccent(hex: string) {
		draft.accent_color = hex.toUpperCase();
		applyDraftPreview();
	}

	function handleHexInput(raw: string) {
		const normalized = raw.startsWith('#') ? raw.toUpperCase() : `#${raw.toUpperCase()}`;
		draft.accent_color = normalized;
		if (/^#[0-9A-F]{6}$/.test(normalized)) {
			applyDraftPreview();
		}
	}

	async function optimizeImageToDataUrl(file: File, maxDim: number): Promise<string> {
		const isSvg =
			file.type === 'image/svg+xml' || file.name.toLowerCase().endsWith('.svg');
		if (isSvg) {
			throw new Error('Format SVG tidak diizinkan demi keamanan. Gunakan PNG, WebP, JPG, GIF, atau ICO.');
		}

		const isIco =
			file.type === 'image/x-icon' ||
			file.type === 'image/vnd.microsoft.icon' ||
			file.name.toLowerCase().endsWith('.ico');

		const rawDataUrl = await new Promise<string>((resolve, reject) => {
			const reader = new FileReader();
			reader.onload = () => resolve(String(reader.result ?? ''));
			reader.onerror = () => reject(new Error('Gagal membaca file gambar.'));
			reader.readAsDataURL(file);
		});

		if (isIco) {
			if (rawDataUrl.length > 700_000) {
				throw new Error('Ukuran file ICO terlalu besar (maksimal 500 KB).');
			}
			return rawDataUrl;
		}

		// Downscale raster images cleanly on an offscreen canvas while keeping transparency
		return await new Promise<string>((resolve, reject) => {
			const img = new Image();
			img.onload = () => {
				let width = img.naturalWidth || img.width;
				let height = img.naturalHeight || img.height;
				if (width > maxDim || height > maxDim) {
					const ratio = Math.min(maxDim / width, maxDim / height);
					width = Math.max(1, Math.round(width * ratio));
					height = Math.max(1, Math.round(height * ratio));
				}

				const canvas = document.createElement('canvas');
				canvas.width = width;
				canvas.height = height;
				const ctx = canvas.getContext('2d');
				if (!ctx) {
					resolve(rawDataUrl);
					return;
				}
				ctx.clearRect(0, 0, width, height);
				ctx.drawImage(img, 0, 0, width, height);
				resolve(canvas.toDataURL('image/png'));
			};
			img.onerror = () => reject(new Error('File gambar tidak valid atau rusak.'));
			img.src = rawDataUrl;
		});
	}

	async function handleLogoUpload(event: Event) {
		const input = event.currentTarget as HTMLInputElement;
		const file = input.files?.[0];
		if (!file) return;

		errorMessage = null;
		try {
			const dataUrl = await optimizeImageToDataUrl(file, 256);
			draft.logo_data_url = dataUrl;
			draft.logo_mode = 'image';
			applyDraftPreview();
		} catch (err) {
			errorMessage = err instanceof Error ? err.message : 'Gagal memproses gambar logo.';
		} finally {
			input.value = '';
		}
	}

	async function handleFaviconUpload(event: Event) {
		const input = event.currentTarget as HTMLInputElement;
		const file = input.files?.[0];
		if (!file) return;

		errorMessage = null;
		try {
			const dataUrl = await optimizeImageToDataUrl(file, 96);
			draft.favicon_data_url = dataUrl;
			applyDraftPreview();
		} catch (err) {
			errorMessage = err instanceof Error ? err.message : 'Gagal memproses file favicon.';
		} finally {
			input.value = '';
		}
	}

	function removeCustomLogo() {
		draft.logo_data_url = '';
		draft.logo_mode = 'icon';
		applyDraftPreview();
	}

	function removeCustomFavicon() {
		draft.favicon_data_url = '';
		applyDraftPreview();
	}

	function discardChanges() {
		draft = { ...branding.saved };
		branding.revertPreview();
		errorMessage = null;
	}

	async function loadBranding() {
		loading = true;
		errorMessage = null;
		try {
			const res = await branding.refresh();
			draft = { ...branding.saved };
			if (res?.system?.locale_default) localeDefault = res.system.locale_default;
			if (res?.system?.timezone_default) timezoneDefault = res.system.timezone_default;
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat pengaturan branding.';
		} finally {
			loading = false;
		}
	}

	async function saveBranding() {
		if (!/^#[0-9A-Fa-f]{6}$/.test(draft.accent_color)) {
			errorMessage = 'Kode warna aksen harus format HEX 6 digit (contoh: #2563EB).';
			return;
		}

		saving = true;
		errorMessage = null;
		try {
			const res = await api.put<BrandingApiPayload>('/api/v1/branding', {
				branding: draft,
				locale_default: localeDefault,
				timezone_default: timezoneDefault
			});
			const committed = branding.commitSaved(res);
			draft = { ...committed };
			if (res.system?.locale_default) {
				localeDefault = res.system.locale_default;
				i18n.setLocale(res.system.locale_default);
			}
			if (res.system?.timezone_default) timezoneDefault = res.system.timezone_default;
			showSuccess(i18n.t('branding.saveSuccess'));
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan pengaturan branding.';
		} finally {
			saving = false;
		}
	}

	async function handleResetDefault() {
		resetting = true;
		errorMessage = null;
		try {
			const res = await api.post<BrandingApiPayload>('/api/v1/branding/reset', {});
			const committed = branding.commitSaved(res);
			draft = { ...committed };
			confirmReset = false;
			showSuccess('Branding dikembalikan ke tampilan bawaan.');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mereset branding.';
		} finally {
			resetting = false;
		}
	}

	onMount(() => {
		void loadBranding();
	});

	onDestroy(() => {
		if (branding.previewing) {
			branding.revertPreview();
		}
	});
</script>

<svelte:head>
	<title>{branding.pageTitle('Branding & Tema')}</title>
</svelte:head>

<div class="space-y-6 pb-10">
	<!-- =========================================================================
	     UNIFIED STICKY DOCK: Action Toolbar + Collapsible Live Preview Stage
	     Follows scroll smoothly (sticky top-16 z-20) and toggles open/closed!
	     ========================================================================= -->
	<div
		class="isolate sticky top-16 z-20 overflow-hidden rounded-2xl border border-border bg-card text-card-foreground shadow-md"
	>
		<!-- Always-Visible Top Toolbar -->
		<div
			class="flex flex-col gap-3 bg-card px-4 py-3 @2xl:flex-row @2xl:items-center @2xl:justify-between"
		>
			<div class="min-w-0 flex-1">
				<div class="flex flex-wrap items-center gap-2">
					<h2 class="truncate text-base font-bold tracking-tight text-foreground">
						{i18n.t('branding.title')}
					</h2>
					{#if isDirty}
						<Badge variant="secondary" class="shrink-0 bg-accent text-accent-foreground">
							{i18n.locale === 'id' ? 'Belum Disimpan' : 'Unsaved Changes'}
						</Badge>
					{/if}
				</div>
				<p class="mt-0.5 truncate text-xs text-muted-foreground">
					{i18n.t('branding.subtitle')}
				</p>
			</div>

			<div class="flex shrink-0 flex-wrap items-center gap-2 @2xl:flex-nowrap @2xl:justify-end">
				<Button
					variant="outline"
					size="sm"
					onclick={() => (previewOpen = !previewOpen)}
					class="shrink-0 whitespace-nowrap"
				>
					{#if previewOpen}
						<EyeOff class="mr-1.5 size-3.5 text-primary" />
						<span>{i18n.t('branding.closePreview')}</span>
						<ChevronUp class="ml-1 size-3.5 opacity-65" />
					{:else}
						<Eye class="mr-1.5 size-3.5 text-primary" />
						<span>{i18n.t('branding.openPreview')}</span>
						<ChevronDown class="ml-1 size-3.5 opacity-65" />
					{/if}
				</Button>

				{#if isDirty}
					<Button
						variant="outline"
						size="sm"
						class="shrink-0 whitespace-nowrap"
						onclick={discardChanges}
						disabled={saving}
					>
						<Undo2 class="mr-1.5 size-3.5" />
						{i18n.t('common.cancel')}
					</Button>
				{/if}

				{#if confirmReset}
					<div
						class="flex shrink-0 items-center gap-1.5 rounded-lg border border-destructive/30 bg-destructive/5 px-2.5 py-1 whitespace-nowrap"
					>
						<span class="text-xs font-medium text-destructive">Reset?</span>
						<Button
							variant="destructive"
							size="sm"
							class="h-7 shrink-0 px-2.5 text-xs"
							onclick={handleResetDefault}
							disabled={resetting}
						>
							{resetting ? '...' : 'Ya'}
						</Button>
						<Button
							variant="ghost"
							size="sm"
							class="h-7 shrink-0 px-2 text-xs"
							onclick={() => (confirmReset = false)}
							disabled={resetting}
						>
							Tidak
						</Button>
					</div>
				{:else}
					<Button
						variant="outline"
						size="sm"
						class="shrink-0 whitespace-nowrap"
						onclick={() => (confirmReset = true)}
						disabled={saving || loading}
					>
						<RotateCcw class="mr-1.5 size-3.5" />
						{i18n.t('common.reset')}
					</Button>
				{/if}

				<Button
					size="sm"
					onclick={saveBranding}
					disabled={saving || loading}
					class="shrink-0 bg-primary whitespace-nowrap text-primary-foreground shadow-xs hover:bg-brand-hover"
				>
					<Save class="mr-1.5 size-3.5" />
					{saving ? i18n.t('common.saving') : i18n.t('common.save')}
				</Button>
			</div>
		</div>

		<!-- Collapsible Live Preview Drawer (inside sticky dock!) -->
		{#if previewOpen}
			<div transition:slide={{ duration: 220, easing: cubicOut }} class="border-t border-border">
				<div
					class="flex flex-wrap items-center justify-between gap-2 border-b border-border bg-card px-4 py-2"
				>
					<div class="flex items-center gap-1.5 text-xs font-semibold text-foreground">
						<Eye class="size-3.5 text-primary" />
						<span>{i18n.locale === 'id' ? 'Pratinjau Langsung' : 'Live Preview'}</span>
					</div>
					<div
						class="inline-flex flex-wrap rounded-lg border border-border bg-muted/60 p-0.5 text-xs"
					>
						<button
							type="button"
							onclick={() => (previewTab = 'workspace')}
							class="inline-flex items-center gap-1.5 rounded-md px-2.5 py-1 font-medium transition-colors {previewTab ===
							'workspace'
								? 'bg-primary text-primary-foreground shadow-2xs'
								: 'text-muted-foreground hover:text-foreground'}"
						>
							<Monitor class="size-3.5" />
							Workspace
						</button>
						<button
							type="button"
							onclick={() => (previewTab = 'login')}
							class="inline-flex items-center gap-1.5 rounded-md px-2.5 py-1 font-medium transition-colors {previewTab ===
							'login'
								? 'bg-primary text-primary-foreground shadow-2xs'
								: 'text-muted-foreground hover:text-foreground'}"
						>
							<Lock class="size-3.5" />
							{i18n.locale === 'id' ? 'Halaman Login' : 'Login Page'}
						</button>
						<button
							type="button"
							onclick={() => (previewTab = 'preloader')}
							class="inline-flex items-center gap-1.5 rounded-md px-2.5 py-1 font-medium transition-colors {previewTab ===
							'preloader'
								? 'bg-primary text-primary-foreground shadow-2xs'
								: 'text-muted-foreground hover:text-foreground'}"
						>
							<LoaderCircle class="size-3.5" />
							Preloader
						</button>
					</div>
				</div>

				{#if previewTab === 'workspace'}
					<div class="flex min-h-[190px] flex-col @lg:flex-row" style="background: var(--background);">
						<!-- Mini Sidebar -->
						<div
							class="flex w-full shrink-0 flex-col justify-between border-b p-3 @lg:w-46 @lg:border-r @lg:border-b-0"
							style="background: var(--sidebar); color: var(--sidebar-foreground); border-color: var(--sidebar-border);"
						>
							<div class="space-y-2.5">
								<BriskLogo
									size="sm"
									inverted={draft.sidebar_style === 'dark' || theme.isDark}
									configOverride={draft}
								/>
								<div class="space-y-1 pt-0.5 text-xs">
									<div
										class="flex items-center gap-2 rounded-lg px-2.5 py-1.5 font-semibold"
										style="background: var(--primary); color: var(--primary-foreground);"
									>
										<span class="size-2 rounded-full bg-current opacity-80"></span>
										<span>Dashboard</span>
									</div>
									<div class="flex items-center gap-2 rounded-lg px-2.5 py-1 opacity-70">
										<span class="size-2 rounded-full bg-current opacity-40"></span>
										<span>{i18n.locale === 'id' ? 'Daftar Tiket' : 'Ticket List'}</span>
									</div>
								</div>
							</div>
							<div
								class="mt-2 flex items-center gap-2 border-t pt-2 text-[11px] opacity-80"
								style="border-color: var(--sidebar-border);"
							>
								<span
									class="flex size-5 items-center justify-center rounded-full bg-primary/20 text-[9px] font-bold text-primary"
								>
									AD
								</span>
								<span class="truncate font-medium">{draft.organization || draft.app_name}</span>
							</div>
						</div>

						<!-- Mini Main Workspace -->
						<div class="flex min-w-0 flex-1 flex-col justify-between p-3.5 text-foreground">
							<div class="flex items-center justify-between gap-2 border-b pb-2">
								<span class="truncate text-xs font-semibold text-foreground">
									{draft.header_title.trim() ||
										(draft.app_subtitle
											? `${draft.app_name} — ${draft.app_subtitle}`
											: draft.app_name)}
								</span>
								<span
									class="shrink-0 rounded-full bg-accent px-2.5 py-0.5 text-[10px] font-semibold text-accent-foreground"
								>
									{i18n.locale === 'id' ? 'Aksen Aktif' : 'Active Accent'}
								</span>
							</div>

							<div class="my-2.5 grid gap-2.5 @lg:grid-cols-2">
								<div class="rounded-xl border bg-card p-2.5 shadow-2xs">
									<div class="text-[11px] text-muted-foreground">{i18n.locale === 'id' ? 'Tiket Aktif' : 'Active Tickets'}</div>
									<div class="mt-0.5 text-lg font-bold text-primary">24</div>
								</div>
								<div class="flex flex-col justify-between rounded-xl border bg-card p-2.5 shadow-2xs">
									<div class="text-[11px] text-muted-foreground">{i18n.locale === 'id' ? 'Contoh Tombol Utama' : 'Primary Button Sample'}</div>
									<div class="mt-1.5 flex items-center gap-2">
										<span
											class="inline-flex items-center rounded-lg bg-primary px-2.5 py-1 text-[11px] font-semibold text-primary-foreground"
										>
											{i18n.locale === 'id' ? 'Kirim Balasan' : 'Send Reply'}
										</span>
										<span
											class="inline-flex items-center rounded-lg border border-primary/25 bg-accent px-2 py-0.5 text-[11px] font-medium text-accent-foreground"
										>
											#14008
										</span>
									</div>
								</div>
							</div>

							<div class="flex items-center justify-between text-[11px] text-muted-foreground">
								<span>{branding.footerDisplay}</span>
								{#if draft.show_powered_by}
									<span class="rounded-full border px-2 py-0.5 text-[10px]">Powered by Zammad</span>
								{:else}
									<span class="text-[10px] italic">White-label penuh</span>
								{/if}
							</div>
						</div>
					</div>
				{:else if previewTab === 'login'}
					<div
						class="relative flex min-h-[195px] flex-col items-center justify-center overflow-hidden p-4 {draft.login_theme ===
						'dark'
							? 'bg-[#121215] text-[#FAF9F6]'
							: 'bg-background text-foreground'}"
					>
						<LoginBackdrop pattern={draft.login_pattern} theme={draft.login_theme} compact />

						<div
							class="relative z-10 w-full max-w-xs rounded-2xl border p-3.5 backdrop-blur-md {draft.login_theme ===
							'dark'
								? 'border-white/10 bg-[#18181D]/90'
								: 'border-border bg-card/95 shadow-md'}"
						>
							<div class="mb-2.5 flex items-center gap-2.5">
								<BriskLogo
									size="sm"
									showText={false}
									inverted={draft.login_theme === 'dark'}
									configOverride={draft}
								/>
								<div class="min-w-0">
									<div class="truncate text-sm font-bold">{draft.login_heading || 'Masuk'}</div>
									<div class="truncate text-[10px] opacity-70">
										{draft.login_subheading || 'Masukkan akun Anda'}
									</div>
								</div>
							</div>
							<div class="space-y-1.5">
								<div
									class="h-7 rounded-lg border px-2.5 py-1 text-[11px] opacity-60 {draft.login_theme ===
									'dark'
										? 'border-white/10 bg-[#111114]'
										: 'border-input bg-background'}"
								>
									nama@instansi.id
								</div>
								<div
									class="flex h-7 items-center justify-center rounded-lg bg-primary text-[11px] font-semibold text-primary-foreground"
								>
									Masuk →
								</div>
							</div>
						</div>
					</div>
				{:else}
					<BriskPreloader embedded configOverride={draft} />
				{/if}
			</div>
		{/if}
	</div>

	{#if errorMessage}
		<div
			transition:fade={{ duration: 150 }}
			class="flex items-center gap-2.5 rounded-xl border border-destructive/30 bg-destructive/10 px-4 py-3 text-xs font-medium text-destructive"
		>
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	<!-- =========================================================================
	     1. IDENTITAS BRAND & ORGANISASI
	     ========================================================================= -->
	<Card.Root>
		<Card.Header class="pb-4">
			<Card.Title class="flex items-center gap-2 text-base">
				<Building2 class="size-4 text-primary" />
				<span>{i18n.locale === 'id' ? '1. Identitas Aplikasi & Organisasi' : '1. Application & Organization Identity'}</span>
			</Card.Title>
			<Card.Description>
				{i18n.locale === 'id'
					? 'Nama utama aplikasi, tagline pendamping, judul pada bar atas, serta nama instansi/perusahaan.'
					: 'Main application name, tagline, top bar header title, and organization name.'}
			</Card.Description>
		</Card.Header>
		<Card.Content class="grid gap-4 @lg:grid-cols-2">
			<div class="space-y-1.5">
				<Label for="b-app-name">{i18n.locale === 'id' ? 'Nama Aplikasi / Brand' : 'Application / Brand Name'}</Label>
				<Input
					id="b-app-name"
					bind:value={draft.app_name}
					oninput={applyDraftPreview}
					placeholder="Contoh: Brisk / Helpdesk TIK"
					maxlength={60}
				/>
				<p class="text-[11px] text-muted-foreground">
					{i18n.locale === 'id'
						? 'Muncul di sidebar, halaman login, preloader, dan judul tab browser.'
						: 'Shown in the sidebar, login page, preloader, and browser tab title.'}
				</p>
			</div>

			<div class="space-y-1.5">
				<Label for="b-subtitle">{i18n.locale === 'id' ? 'Subjudul / Tagline Singkat' : 'Subtitle / Short Tagline'}</Label>
				<Input
					id="b-subtitle"
					bind:value={draft.app_subtitle}
					oninput={applyDraftPreview}
					placeholder="Contoh: IT Helpdesk / Layanan Pelanggan"
					maxlength={60}
				/>
				<p class="text-[11px] text-muted-foreground">
					{i18n.locale === 'id'
						? 'Kosongkan jika hanya ingin menampilkan nama aplikasi saja.'
						: 'Leave blank to display only the application name.'}
				</p>
			</div>

			<div class="space-y-1.5 @lg:col-span-2">
				<Label for="b-header">{i18n.locale === 'id' ? 'Judul Header Portal (Top Bar Desktop)' : 'Portal Header Title (Desktop Top Bar)'}</Label>
				<Input
					id="b-header"
					bind:value={draft.header_title}
					oninput={applyDraftPreview}
					placeholder="Contoh: Portal Layanan Bantuan & Tiket Terpadu"
					maxlength={120}
				/>
			</div>

			<div class="space-y-1.5">
				<Label for="b-org">{i18n.locale === 'id' ? 'Nama Organisasi / Instansi' : 'Organization Name'}</Label>
				<Input
					id="b-org"
					bind:value={draft.organization}
					oninput={applyDraftPreview}
					placeholder="Contoh: PT Nusantara Digital"
					maxlength={100}
				/>
				<p class="text-[11px] text-muted-foreground">
					Tersinkron otomatis ke footer notifikasi email Zammad.
				</p>
			</div>

			<div class="space-y-1.5">
				<Label for="b-footer">Teks Copyright Footer (Opsional)</Label>
				<Input
					id="b-footer"
					bind:value={draft.footer_text}
					oninput={applyDraftPreview}
					placeholder="Otomatis: © {new Date().getFullYear()} {draft.organization || draft.app_name}"
					maxlength={120}
				/>
			</div>
		</Card.Content>
	</Card.Root>

	<!-- =========================================================================
	     2. LOGO, IKON LAMBANG & FAVICON
	     ========================================================================= -->
	<Card.Root>
		<Card.Header class="pb-4">
			<Card.Title class="flex items-center gap-2 text-base">
				<ImagePlus class="size-4 text-primary" />
				<span>{i18n.locale === 'id' ? '2. Logo, Lambang Ikon & Favicon' : '2. Logo, Icon Mark & Favicon'}</span>
			</Card.Title>
			<Card.Description>
				{i18n.locale === 'id'
					? 'Pilih dari 10 lambang vektor tajam bawaan atau unggah file logo instansi/perusahaan sendiri.'
					: 'Choose from 10 crisp built-in vector emblems or upload your own organization logo.'}
			</Card.Description>
		</Card.Header>
		<Card.Content class="space-y-6">
			<!-- Mode Selector -->
			<div class="grid grid-cols-1 gap-2 @lg:grid-cols-2">
				<button
					type="button"
					onclick={() => {
						draft.logo_mode = 'icon';
						applyDraftPreview();
					}}
					class="flex items-center justify-center gap-2 rounded-xl border px-3.5 py-2.5 text-xs font-semibold whitespace-nowrap transition-colors {draft.logo_mode ===
					'icon'
						? 'border-primary bg-accent text-accent-foreground ring-2 ring-primary/15'
						: 'bg-card text-muted-foreground hover:border-primary/40 hover:text-foreground'}"
				>
					<Sparkles class="size-3.5 shrink-0" />
					<span>{i18n.locale === 'id' ? 'Preset Ikon Vektor (10 Pilihan)' : 'Vector Icon Presets (10 Options)'}</span>
				</button>

				<button
					type="button"
					onclick={() => logoFileInput?.click()}
					class="flex items-center justify-center gap-2 rounded-xl border px-3.5 py-2.5 text-xs font-semibold whitespace-nowrap transition-colors {draft.logo_mode ===
					'image'
						? 'border-primary bg-accent text-accent-foreground ring-2 ring-primary/15'
						: 'bg-card text-muted-foreground hover:border-primary/40 hover:text-foreground'}"
				>
					<ImagePlus class="size-3.5 shrink-0" />
					<span>{draft.logo_data_url ? (i18n.locale === 'id' ? 'Ganti Gambar Logo Kustom' : 'Replace Custom Logo') : (i18n.locale === 'id' ? 'Upload Logo (PNG / SVG / WebP)' : 'Upload Logo (PNG / SVG / WebP)')}</span>
				</button>

				<input
					bind:this={logoFileInput}
					type="file"
					accept="image/png,image/webp,image/jpeg,image/gif"
					class="hidden"
					onchange={handleLogoUpload}
				/>
			</div>

			{#if draft.logo_mode === 'image' && draft.logo_data_url}
				<div class="flex flex-col justify-between gap-3 rounded-xl border bg-muted/30 p-3.5 @lg:flex-row @lg:items-center">
					<div class="flex min-w-0 items-center gap-3.5">
						<div class="flex size-14 shrink-0 items-center justify-center rounded-xl border bg-card p-2">
							<img src={draft.logo_data_url} alt="Logo Kustom" class="size-full object-contain" />
						</div>
						<div class="min-w-0 text-xs">
							<div class="font-semibold text-foreground">{i18n.locale === 'id' ? 'Logo Kustom Aktif' : 'Custom Logo Active'}</div>
							<p class="mt-0.5 text-muted-foreground">
								{#if i18n.locale === 'id'}
									Tips: Pilih bentuk bingkai <strong>Tanpa Bingkai</strong> di bawah jika logo PNG/SVG Anda sudah memiliki bentuk sendiri.
								{:else}
									Tip: Choose <strong>No Frame</strong> below if your PNG/SVG logo already has its own shape.
								{/if}
							</p>
						</div>
					</div>
					<Button
						variant="outline"
						size="sm"
						class="shrink-0 text-xs text-destructive hover:bg-destructive/10 hover:text-destructive"
						onclick={removeCustomLogo}
					>
						<Trash2 class="mr-1.5 size-3.5" />
						{i18n.locale === 'id' ? 'Hapus Logo' : 'Remove Logo'}
					</Button>
				</div>
			{:else}
				<!-- 10 Curated Vector Icon Presets -->
				<div class="space-y-2">
					<Label class="text-xs text-muted-foreground">{i18n.locale === 'id' ? 'Pilih Lambang Ikon Aplikasi' : 'Choose App Icon Mark'}</Label>
					<div class="grid grid-cols-2 gap-2.5 @md:grid-cols-3 @2xl:grid-cols-5">
						{#each LOGO_ICON_PRESETS as preset (preset.id)}
							{@const selected = draft.logo_icon === preset.id && draft.logo_mode === 'icon'}
							<button
								type="button"
								onclick={() => {
									draft.logo_mode = 'icon';
									draft.logo_icon = preset.id as LogoIconKey;
									applyDraftPreview();
								}}
								class="flex flex-col items-center gap-2 rounded-xl border p-3 text-center transition-all {selected
									? 'border-primary bg-accent text-accent-foreground ring-2 ring-primary/20'
									: 'bg-card text-muted-foreground hover:border-primary/40 hover:text-foreground'}"
							>
								<svg viewBox="0 0 24 24" fill="none" class="size-5 text-primary">
									{@html getLogoIconSvg(preset.id)}
								</svg>
								<span class="text-[11px] font-medium">{preset.label}</span>
							</button>
						{/each}
					</div>
				</div>
			{/if}

			<!-- Logo Frame Shape -->
			<div class="space-y-2">
				<Label class="text-xs text-muted-foreground">{i18n.locale === 'id' ? 'Bentuk Bingkai Logo' : 'Logo Frame Shape'}</Label>
				<div class="grid grid-cols-2 gap-2.5 @2xl:grid-cols-4">
					{#each shapeOptions as opt (opt.id)}
						<button
							type="button"
							onclick={() => {
								draft.logo_shape = opt.id;
								applyDraftPreview();
							}}
							class="flex flex-col items-start rounded-xl border p-3 text-left transition-all {draft.logo_shape ===
							opt.id
								? 'border-primary bg-accent/70 ring-2 ring-primary/20'
								: 'bg-card hover:border-primary/40'}"
						>
							<div class="mb-2">
								<BriskLogo
									size="sm"
									showText={false}
									configOverride={{ ...draft, logo_shape: opt.id }}
								/>
							</div>
							<span class="text-xs font-semibold text-foreground">{opt.label}</span>
							<span class="text-[11px] text-muted-foreground">{opt.desc}</span>
						</button>
					{/each}
				</div>
			</div>

			<!-- Custom Favicon -->
			<div class="flex flex-col justify-between gap-3 rounded-xl border bg-muted/25 p-3.5 @lg:flex-row @lg:items-center">
				<div class="flex min-w-0 flex-1 items-center gap-3">
					<img
						src={branding.faviconHref}
						alt="Favicon Preview"
						class="size-9 shrink-0 rounded-lg border bg-card p-1 object-contain"
					/>
					<div class="min-w-0 text-xs">
						<div class="font-semibold text-foreground">{i18n.locale === 'id' ? 'Ikon Tab Browser (Favicon)' : 'Browser Tab Icon (Favicon)'}</div>
						<p class="text-muted-foreground">
							{#if draft.favicon_data_url}
								{i18n.locale === 'id' ? 'Menggunakan file favicon kustom yang diunggah.' : 'Using uploaded custom favicon file.'}
							{:else}
								{i18n.locale === 'id' ? 'Otomatis menyesuaikan warna aksen & logo aplikasi secara dinamis.' : 'Automatically adapts to your app accent color & logo.'}
							{/if}
						</p>
					</div>
				</div>
				<div class="flex shrink-0 items-center gap-2">
					<Button variant="outline" size="sm" class="shrink-0 whitespace-nowrap text-xs" onclick={() => faviconFileInput?.click()}>
						Upload Favicon
					</Button>
					{#if draft.favicon_data_url}
						<Button variant="ghost" size="sm" class="shrink-0 whitespace-nowrap text-xs text-destructive" onclick={removeCustomFavicon}>
							{i18n.locale === 'id' ? 'Reset Otomatis' : 'Reset to Auto'}
						</Button>
					{/if}
					<input
						bind:this={faviconFileInput}
						type="file"
						accept="image/png,image/x-icon,image/vnd.microsoft.icon,image/webp"
						class="hidden"
						onchange={handleFaviconUpload}
					/>
				</div>
			</div>
		</Card.Content>
	</Card.Root>

	<!-- =========================================================================
	     3. WARNA AKSEN & PALET TEMA
	     ========================================================================= -->
	<Card.Root>
		<Card.Header class="pb-4">
			<Card.Title class="flex items-center gap-2 text-base">
				<Palette class="size-4 text-primary" />
				<span>{i18n.locale === 'id' ? '3. Warna Aksen Aplikasi' : '3. App Accent Color'}</span>
			</Card.Title>
			<Card.Description>
				{i18n.locale === 'id'
					? 'Mengatur warna tombol utama, navigasi aktif, tautan, indikator fokus, pendaran login, serta badge aksen di seluruh halaman.'
					: 'Controls primary buttons, active navigation, links, focus indicators, login glow, and accent badges across the app.'}
			</Card.Description>
		</Card.Header>
		<Card.Content class="space-y-5">
			<div class="grid grid-cols-1 gap-2.5 @sm:grid-cols-2 @xl:grid-cols-3 @3xl:grid-cols-5">
				{#each ACCENT_PRESETS as preset (preset.id)}
					{@const active = draft.accent_color.toUpperCase() === preset.hex.toUpperCase()}
					<button
						type="button"
						onclick={() => selectAccent(preset.hex)}
						class="group flex items-center gap-2.5 rounded-xl border p-2.5 text-left transition-all {active
							? 'border-primary bg-accent/60 ring-2 ring-primary/20'
							: 'bg-card hover:border-primary/40'}"
					>
						<span
							class="flex size-7 shrink-0 items-center justify-center rounded-full shadow-xs"
							style="background-color: {preset.hex};"
						>
							{#if active}
								<Check class="size-3.5 text-white drop-shadow-xs" />
							{/if}
						</span>
						<span class="min-w-0 flex-1">
							<span class="block truncate text-xs font-semibold text-foreground">{preset.name}</span>
							<span class="block truncate text-[10px] text-muted-foreground">{preset.note}</span>
						</span>
					</button>
				{/each}
			</div>

			<!-- Custom Hex Color Picker -->
			<div class="flex flex-col gap-3 rounded-xl border bg-muted/25 p-3.5 @lg:flex-row @lg:items-center @lg:justify-between">
				<div class="min-w-0 flex-1">
					<div class="text-xs font-semibold text-foreground">{i18n.locale === 'id' ? 'Warna Kustom Bebas (HEX)' : 'Custom Color (HEX)'}</div>
					<p class="text-[11px] text-muted-foreground">
						{i18n.locale === 'id'
							? 'Kontras teks, efek hover, dan warna latar aksen lembut dihitung otomatis.'
							: 'Text contrast, hover states, and soft accent surfaces are calculated automatically.'}
					</p>
				</div>
				<div class="flex shrink-0 items-center gap-2.5">
					<input
						type="color"
						value={/^#[0-9A-Fa-f]{6}$/.test(draft.accent_color) ? draft.accent_color : DEFAULT_BRANDING.accent_color}
						oninput={(e) => selectAccent((e.currentTarget as HTMLInputElement).value)}
						class="h-9 w-12 cursor-pointer rounded-lg border bg-card p-0.5"
						aria-label={i18n.locale === 'id' ? 'Pilih warna aksen' : 'Pick accent color'}
					/>
					<Input
						value={draft.accent_color}
						oninput={(e) => handleHexInput((e.currentTarget as HTMLInputElement).value)}
						placeholder="#2563EB"
						maxlength={7}
						class="h-9 w-28 font-mono text-xs uppercase"
					/>
				</div>
			</div>
		</Card.Content>
	</Card.Root>

	<!-- =========================================================================
	     4. NUANSA PERMUKAAN, SIDEBAR, SUDUT & TIPOGRAFI
	     ========================================================================= -->
	<Card.Root>
		<Card.Header class="pb-4">
			<Card.Title class="flex items-center gap-2 text-base">
				<LayoutTemplate class="size-4 text-primary" />
				<span>{i18n.locale === 'id' ? '4. Gaya Permukaan, Sidebar, Sudut & Tipografi' : '4. Surface, Sidebar, Radius & Typography'}</span>
			</Card.Title>
			<Card.Description>
				{i18n.locale === 'id'
					? 'Kombinasikan karakter kanvas workspace, kontras sidebar, kelengkungan kartu, dan jenis huruf.'
					: 'Combine workspace canvas style, sidebar contrast, card corner radius, and font family.'}
			</Card.Description>
		</Card.Header>
		<Card.Content class="space-y-6">
			<!-- Surface Theme -->
			<div class="space-y-2">
				<Label class="text-xs text-muted-foreground">{i18n.locale === 'id' ? 'Nuansa Permukaan Workspace' : 'Workspace Surface Theme'}</Label>
				<div class="grid grid-cols-2 gap-2.5 @2xl:grid-cols-4">
					{#each surfaceOptions as surf (surf.id)}
						<button
							type="button"
							onclick={() => {
								draft.surface_theme = surf.id;
								applyDraftPreview();
							}}
							class="flex flex-col items-start rounded-xl border p-3 text-left transition-all {draft.surface_theme ===
							surf.id
								? 'border-primary bg-accent/60 ring-2 ring-primary/20'
								: 'bg-card hover:border-primary/40'}"
						>
							<span
								class="mb-2 size-6 rounded-md border shadow-2xs"
								style="background: {surf.swatch};"
							></span>
							<span class="text-xs font-semibold text-foreground">{surf.label}</span>
							<span class="mt-0.5 text-[11px] text-muted-foreground">{surf.desc}</span>
						</button>
					{/each}
				</div>
			</div>

			<!-- Sidebar Style -->
			<div class="space-y-2">
				<Label class="text-xs text-muted-foreground">{i18n.locale === 'id' ? 'Gaya Sidebar Desktop' : 'Desktop Sidebar Style'}</Label>
				<div class="grid grid-cols-1 gap-2.5 @xl:grid-cols-3">
					{#each sidebarOptions as sb (sb.id)}
						<button
							type="button"
							onclick={() => {
								draft.sidebar_style = sb.id;
								applyDraftPreview();
							}}
							class="flex items-start gap-3 rounded-xl border p-3 text-left transition-all {draft.sidebar_style ===
							sb.id
								? 'border-primary bg-accent/60 ring-2 ring-primary/20'
								: 'bg-card hover:border-primary/40'}"
						>
							<span
								class="mt-0.5 flex h-7 w-9 shrink-0 overflow-hidden rounded-md border {sb.id === 'dark'
									? 'border-zinc-700'
									: 'border-border'}"
							>
								<span
									class="w-3.5 border-r {sb.id === 'dark'
										? 'border-zinc-700 bg-[#141418]'
										: sb.id === 'white'
											? 'bg-white'
											: 'bg-[#FAF9F6]'}"
								></span>
								<span class="flex-1 bg-muted/60"></span>
							</span>
							<span class="min-w-0">
								<span class="block text-xs font-semibold text-foreground">{sb.label}</span>
								<span class="block text-[11px] text-muted-foreground">{sb.desc}</span>
							</span>
						</button>
					{/each}
				</div>
			</div>

			<!-- Corner Radius & Font Preset -->
			<div class="grid grid-cols-1 gap-5 @2xl:grid-cols-2">
				<div class="space-y-2">
					<Label class="text-xs text-muted-foreground">{i18n.locale === 'id' ? 'Kelengkungan Sudut Komponen' : 'Component Corner Radius'}</Label>
					<div class="grid grid-cols-3 gap-2">
						{#each radiusOptions as rad (rad.id)}
							<button
								type="button"
								onclick={() => {
									draft.radius_preset = rad.id;
									applyDraftPreview();
								}}
								class="flex flex-col items-center gap-2 rounded-xl border p-3 text-center transition-all {draft.radius_preset ===
								rad.id
									? 'border-primary bg-accent/60 ring-2 ring-primary/20'
									: 'bg-card hover:border-primary/40'}"
							>
								<span class="h-6 w-10 border-2 border-primary bg-primary/10 {rad.sample}"></span>
								<span class="text-[11px] font-semibold">{rad.label}</span>
							</button>
						{/each}
					</div>
				</div>

				<div class="space-y-2">
					<Label class="text-xs text-muted-foreground">{i18n.locale === 'id' ? 'Karakter Tipografi' : 'Typography'}</Label>
					<div class="grid grid-cols-2 gap-2">
						{#each fontOptions as fn (fn.id)}
							<button
								type="button"
								onclick={() => {
									draft.font_preset = fn.id;
									applyDraftPreview();
								}}
								class="flex flex-col items-start rounded-xl border p-2.5 text-left transition-all {draft.font_preset ===
								fn.id
									? 'border-primary bg-accent/60 ring-2 ring-primary/20'
									: 'bg-card hover:border-primary/40'}"
							>
								<span class="text-xs font-semibold text-foreground">{fn.label}</span>
								<span class="text-[10px] text-muted-foreground">{fn.desc}</span>
							</button>
						{/each}
					</div>
				</div>
			</div>
		</Card.Content>
	</Card.Root>

	<!-- =========================================================================
	     5. HALAMAN LOGIN
	     ========================================================================= -->
	<Card.Root>
		<Card.Header class="pb-4">
			<Card.Title class="flex items-center gap-2 text-base">
				<KeyRound class="size-4 text-primary" />
				<span>{i18n.locale === 'id' ? '5. Kustomisasi Halaman Login' : '5. Login Page Customization'}</span>
			</Card.Title>
			<Card.Description>
				{i18n.locale === 'id'
					? 'Atur suasana halaman masuk (tema kanvas gelap/terang, motif animasi latar belakang, serta teks sapaan).'
					: 'Configure the sign-in screen (light/dark canvas, animated background pattern, and welcome text).'}
			</Card.Description>
		</Card.Header>
		<Card.Content class="space-y-5">
			<div class="grid grid-cols-1 gap-4 @2xl:grid-cols-2">
				<div class="space-y-2">
					<Label class="text-xs text-muted-foreground">{i18n.locale === 'id' ? 'Tema Kanvas Login' : 'Login Canvas Theme'}</Label>
					<div class="grid grid-cols-2 gap-2">
						{#each loginThemeOptions as lt (lt.id)}
							<button
								type="button"
								onclick={() => {
									draft.login_theme = lt.id;
									previewTab = 'login';
									applyDraftPreview();
								}}
								class="flex flex-col items-start rounded-xl border p-3 text-left transition-all {draft.login_theme ===
								lt.id
									? 'border-primary bg-accent/60 ring-2 ring-primary/20'
									: 'bg-card hover:border-primary/40'}"
							>
								<span class="text-xs font-semibold text-foreground">{lt.label}</span>
								<span class="mt-0.5 text-[10px] text-muted-foreground">{lt.desc}</span>
							</button>
						{/each}
					</div>
				</div>

				<div class="space-y-2">
					<Label class="text-xs text-muted-foreground">{i18n.locale === 'id' ? 'Motif Animasi Latar Login' : 'Login Background Pattern'}</Label>
					<div class="grid grid-cols-2 gap-2">
						{#each loginPatternOptions as lp (lp.id)}
							<button
								type="button"
								onclick={() => {
									draft.login_pattern = lp.id;
									previewTab = 'login';
									applyDraftPreview();
								}}
								class="flex flex-col items-start rounded-xl border p-2.5 text-left transition-all {draft.login_pattern ===
								lp.id
									? 'border-primary bg-accent/60 ring-2 ring-primary/20'
									: 'bg-card hover:border-primary/40'}"
							>
								<span class="text-xs font-semibold text-foreground">{lp.label}</span>
								<span class="text-[10px] text-muted-foreground">{lp.desc}</span>
							</button>
						{/each}
					</div>
				</div>
			</div>

			<div class="grid gap-4 @lg:grid-cols-2">
				<div class="space-y-1.5">
					<Label for="b-login-heading">{i18n.locale === 'id' ? 'Judul Kartu Login' : 'Login Card Heading'}</Label>
					<Input
						id="b-login-heading"
						bind:value={draft.login_heading}
						oninput={applyDraftPreview}
						placeholder={i18n.locale === 'id' ? 'Masuk' : 'Sign In'}
						maxlength={60}
					/>
				</div>

				<div class="space-y-1.5">
					<Label for="b-login-sub">{i18n.locale === 'id' ? 'Subjudul Kartu Login' : 'Login Card Subheading'}</Label>
					<Input
						id="b-login-sub"
						bind:value={draft.login_subheading}
						oninput={applyDraftPreview}
						placeholder={i18n.locale === 'id' ? 'Masukkan akun Anda untuk mengakses portal.' : 'Enter your account credentials to access the portal.'}
						maxlength={120}
					/>
				</div>
			</div>
		</Card.Content>
	</Card.Root>

	<!-- =========================================================================
	     6. KUSTOMISASI PRELOADER PEMBUKA (Dedicated Spacious Card)
	     ========================================================================= -->
	<Card.Root>
		<Card.Header class="pb-4">
			<div class="flex flex-col justify-between gap-3 @lg:flex-row @lg:items-center">
				<div class="min-w-0 flex-1">
					<Card.Title class="flex items-center gap-2 text-base">
						<LoaderCircle class="size-4 text-primary" />
						<span>{i18n.locale === 'id' ? '6. Kustomisasi Preloader Pembuka' : '6. Startup Preloader Customization'}</span>
					</Card.Title>
					<Card.Description class="mt-1">
						{i18n.locale === 'id'
							? 'Pilih gaya animasi, tema latar, durasi tampil, serta teks status saat portal dibuka.'
							: 'Choose animation style, background theme, display duration, and status text when the portal opens.'}
					</Card.Description>
				</div>
				<Button
					variant="outline"
					size="sm"
					class="shrink-0 self-start whitespace-nowrap text-xs @lg:self-center"
					onclick={() => {
						previewOpen = true;
						previewTab = 'preloader';
					}}
				>
					<Eye class="mr-1.5 size-3.5 text-primary" />
					{i18n.locale === 'id' ? 'Pratinjau Preloader' : 'Preview Preloader'}
				</Button>
			</div>
		</Card.Header>

		<Card.Content class="space-y-5">
			<!-- Enable / Disable Toggle Banner -->
			<label
				class="flex cursor-pointer items-center justify-between gap-3 rounded-xl border bg-muted/25 px-4 py-3 select-none"
			>
				<div class="flex items-start gap-3">
					<input
						type="checkbox"
						bind:checked={draft.show_preloader}
						onchange={() => {
							if (draft.show_preloader) previewTab = 'preloader';
							applyDraftPreview();
						}}
						class="mt-0.5 size-4 rounded border-input accent-primary"
					/>
					<div class="text-xs">
						<div class="font-semibold text-foreground">{i18n.locale === 'id' ? 'Tampilkan Animasi Preloader Pembuka' : 'Show Startup Preloader Animation'}</div>
						<div class="text-muted-foreground">
							{i18n.locale === 'id'
								? 'Matikan opsi ini jika ingin langsung masuk ke halaman tanpa layar animasi pembuka.'
								: 'Disable this to skip the loading screen and open the portal immediately.'}
						</div>
					</div>
				</div>
				<Badge variant="secondary" class="shrink-0">
					{draft.show_preloader ? (i18n.locale === 'id' ? 'Aktif' : 'Active') : (i18n.locale === 'id' ? 'Nonaktif' : 'Inactive')}
				</Badge>
			</label>

			{#if draft.show_preloader}
				<!-- 5 Spacious Horizontal Preloader Style Cards (3-col max so nothing cramps) -->
				<div class="space-y-2">
					<Label class="text-xs text-muted-foreground">{i18n.locale === 'id' ? 'Gaya Animasi Preloader' : 'Preloader Animation Style'}</Label>
					<div class="grid grid-cols-1 gap-2.5 @md:grid-cols-2 @2xl:grid-cols-3">
						{#each preloaderStyleOptions as pst (pst.id)}
							{@const Icon = pst.icon}
							{@const active = draft.preloader_style === pst.id}
							<button
								type="button"
								onclick={() => {
									draft.preloader_style = pst.id;
									previewTab = 'preloader';
									applyDraftPreview();
								}}
								class="flex items-center gap-3 rounded-xl border p-3 text-left transition-all {active
									? 'border-primary bg-accent/70 ring-2 ring-primary/20'
									: 'bg-card hover:border-primary/40'}"
							>
								<span
									class="flex size-9 shrink-0 items-center justify-center rounded-lg border {active
										? 'border-primary/30 bg-primary text-primary-foreground'
										: 'border-border bg-muted/50 text-primary'}"
								>
									<Icon class="size-4" />
								</span>
								<span class="min-w-0 flex-1">
									<span class="block truncate text-xs font-semibold text-foreground">
										{pst.label}
									</span>
									<span class="mt-0.5 block truncate text-[11px] text-muted-foreground">
										{pst.desc}
									</span>
								</span>
							</button>
						{/each}
					</div>
				</div>

				<!-- Two Roomy Columns: Theme Swatches + Clean Duration Cards -->
				<div class="grid grid-cols-1 gap-5 @2xl:grid-cols-2">
					<div class="space-y-2">
						<Label class="text-xs text-muted-foreground">{i18n.locale === 'id' ? 'Tema Latar Preloader' : 'Preloader Background Theme'}</Label>
						<div class="grid grid-cols-3 gap-2.5">
							{#each preloaderThemeOptions as pth (pth.id)}
								{@const active = draft.preloader_theme === pth.id}
								<button
									type="button"
									onclick={() => {
										draft.preloader_theme = pth.id;
										previewTab = 'preloader';
										applyDraftPreview();
									}}
									class="flex flex-col items-center justify-center gap-2 rounded-xl border px-2.5 py-3 text-center transition-all {active
										? 'border-primary bg-accent/70 ring-2 ring-primary/20'
										: 'bg-card hover:border-primary/40'}"
								>
									<span
										class="size-6 rounded-full border border-zinc-300 shadow-2xs"
										style="background: {pth.swatch};"
									></span>
									<span class="w-full truncate text-xs font-semibold text-foreground">
										{pth.label}
									</span>
								</button>
							{/each}
						</div>
					</div>

					<div class="space-y-2">
						<Label class="text-xs text-muted-foreground">{i18n.locale === 'id' ? 'Durasi Tampil' : 'Display Duration'}</Label>
						<div class="grid grid-cols-3 gap-2.5">
							{#each preloaderDurationOptions as pdu (pdu.id)}
								{@const active = draft.preloader_duration === pdu.id}
								<button
									type="button"
									onclick={() => {
										draft.preloader_duration = pdu.id;
										applyDraftPreview();
									}}
									class="flex flex-col items-center justify-center gap-0.5 rounded-xl border px-2.5 py-3 text-center transition-all {active
										? 'border-primary bg-accent/70 ring-2 ring-primary/20'
										: 'bg-card hover:border-primary/40'}"
								>
									<span class="w-full truncate text-xs font-bold text-foreground">{pdu.time}</span>
									<span class="w-full truncate text-[11px] text-muted-foreground">{pdu.tag}</span>
								</button>
							{/each}
						</div>
					</div>
				</div>

				<!-- Full-Width Dedicated Row for Status Text -->
				<div class="space-y-1.5">
					<Label for="b-preloader-text">{i18n.locale === 'id' ? 'Teks Status Preloader' : 'Preloader Status Text'}</Label>
					<Input
						id="b-preloader-text"
						bind:value={draft.preloader_text}
						oninput={() => {
							previewTab = 'preloader';
							applyDraftPreview();
						}}
						placeholder={i18n.locale === 'id' ? 'Contoh: Memuat portal layanan...' : 'Example: Loading support portal...'}
						maxlength={60}
					/>
				</div>
			{/if}
		</Card.Content>
	</Card.Root>

	<!-- =========================================================================
	     7. ATRIBUSI WHITE-LABEL & LOKALISASI SISTEM
	     ========================================================================= -->
	<Card.Root>
		<Card.Header class="pb-4">
			<Card.Title class="flex items-center gap-2 text-base">
				<Globe class="size-4 text-primary" />
				<span>{i18n.t('branding.section7Title')}</span>
			</Card.Title>
			<Card.Description>
				{i18n.t('branding.section7Desc')}
			</Card.Description>
		</Card.Header>
		<Card.Content class="space-y-5">
			<label class="flex cursor-pointer items-start gap-2.5 rounded-xl border bg-muted/25 p-3.5 select-none">
				<input
					type="checkbox"
					bind:checked={draft.show_powered_by}
					onchange={applyDraftPreview}
					class="mt-0.5 size-4 rounded border-input accent-primary"
				/>
				<span class="text-xs">
					<span class="block font-semibold text-foreground">Tampilkan Badge "Powered by Zammad"</span>
					<span class="text-muted-foreground">
						Matikan opsi ini jika instansi/perusahaan Anda menginginkan tampilan <em>full white-label</em> bersih di pojok kanan bawah.
					</span>
				</span>
			</label>

			<div class="grid gap-4 @lg:grid-cols-2">
				<div class="space-y-1.5">
					<Label for="b-locale">{i18n.t('branding.defaultLocale')}</Label>
					<select
						id="b-locale"
						bind:value={localeDefault}
						class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm focus-visible:ring-2 focus-visible:ring-primary/20 focus-visible:outline-none"
					>
						{#each commonLocales as loc (loc.code)}
							<option value={loc.code}>{loc.label}</option>
						{/each}
					</select>
				</div>

				<div class="space-y-1.5">
					<Label for="b-tz">{i18n.t('branding.defaultTimezone')}</Label>
					<select
						id="b-tz"
						bind:value={timezoneDefault}
						class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm focus-visible:ring-2 focus-visible:ring-primary/20 focus-visible:outline-none"
					>
						{#each commonTimezones as tz (tz)}
							<option value={tz}>{tz}</option>
						{/each}
						{#if !commonTimezones.includes(timezoneDefault)}
							<option value={timezoneDefault}>{timezoneDefault}</option>
						{/if}
					</select>
				</div>
			</div>
		</Card.Content>
	</Card.Root>
</div>
