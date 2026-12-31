<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { onMount } from 'svelte';
	import { fade, slide } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { toast } from '#lib/stores/toast.svelte.js';
	import { PASSWORD_RULES, profileUpdateSchema } from '#lib/schemas/security.js';
	import {
		BANNER_PRESETS,
		DEFAULT_PROFILE_BANNER,
		getBannerBackgroundStyle,
		isBannerDark,
		MAX_BANNER_UPLOAD_BYTES,
		normalizeBanner,
		type ProfileBanner
	} from '#lib/utils/profile-banner.js';
	import BannerCropModal from '#lib/components/profile/BannerCropModal.svelte';
	import { clearHoverCardCache } from '#lib/components/UserAvatarHoverCard.svelte';
	import type { ZammadUser } from '#lib/types/zammad.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import {
		AlertCircle,
		ArrowUpRight,
		AtSign,
		Building,
		Camera,
		Check,
		Eye,
		EyeOff,
		Headset,
		ImagePlus,
		KeyRound,
		Lock,
		Mail,
		Palette,
		Phone,
		RotateCcw,
		Save,
		ShieldCheck,
		Star,
		Trash2,
		UserCog,
		UserRound
	} from '@lucide/svelte';

	interface AvatarRecord {
		id: number;
		store_hash: string;
		default: boolean;
		deletable: boolean;
	}

	let profile = $state<ZammadUser | null>(null);
	let avatars = $state<AvatarRecord[]>([]);
	let loading = $state(true);
	let savingProfile = $state(false);
	let uploadingAvatar = $state(false);
	let compressingBanner = $state(false);
	let cropModalSrc = $state<string | null>(null);
	let showPassword = $state(false);
	let showBannerPicker = $state(false);

	let errorMessage = $state<string | null>(null);

	let firstname = $state('');
	let lastname = $state('');
	let email = $state('');
	let department = $state('');
	let phone = $state('');
	let newPassword = $state('');
	let banner = $state<ProfileBanner>({ ...DEFAULT_PROFILE_BANNER });
	let savedBanner = $state<ProfileBanner>({ ...DEFAULT_PROFILE_BANNER });

	let fileInput: HTMLInputElement | undefined = $state();
	let bannerFileInput: HTMLInputElement | undefined = $state();

	function showSuccess(msg: string) {
		toast.success(msg);
	}

	const displayFullname = $derived.by(() => {
		const joined = [firstname.trim(), lastname.trim()].filter(Boolean).join(' ');
		return joined || profile?.fullname || auth.displayName || 'Pengguna';
	});

	const initials = $derived.by(() => {
		return (
			displayFullname
				.split(' ')
				.map((p) => p[0])
				.filter(Boolean)
				.slice(0, 2)
				.join('')
				.toUpperCase() || 'U'
		);
	});

	const roleMeta = $derived.by(() => {
		if (auth.isAdmin) return { label: 'Administrator', icon: ShieldCheck };
		if (auth.isAgent) return { label: 'Petugas Layanan', icon: Headset };
		return { label: 'Pelanggan', icon: UserRound };
	});

	const bannerDark = $derived(isBannerDark(banner));
	const bannerStyle = $derived(getBannerBackgroundStyle(banner));

	const bannerDirty = $derived(
		banner.mode !== savedBanner.mode ||
			banner.preset !== savedBanner.preset ||
			banner.image !== savedBanner.image
	);

	const isDirty = $derived.by(() => {
		if (!profile) return false;
		return (
			firstname.trim() !== (profile.firstname ?? '').trim() ||
			lastname.trim() !== (profile.lastname ?? '').trim() ||
			email.trim() !== (profile.email ?? '').trim() ||
			department.trim() !== (profile.department ?? '').trim() ||
			phone.trim() !== (profile.phone ?? '').trim() ||
			newPassword.trim().length > 0 ||
			bannerDirty
		);
	});

	function resetForm() {
		if (!profile) return;
		firstname = profile.firstname ?? '';
		lastname = profile.lastname ?? '';
		email = profile.email ?? '';
		department = profile.department ?? '';
		phone = profile.phone ?? '';
		newPassword = '';
		banner = { ...savedBanner };
		errorMessage = null;
	}

	async function loadProfile(silent = false) {
		if (!silent) loading = true;
		errorMessage = null;
		try {
			const [me, avList] = await Promise.all([
				api.get<ZammadUser>('/api/v1/users/me'),
				api.get<AvatarRecord[]>('/api/v1/users/avatar').catch(() => [])
			]);
			profile = me;
			firstname = me.firstname ?? '';
			lastname = me.lastname ?? '';
			email = me.email ?? '';
			department = me.department ?? '';
			phone = me.phone ?? '';
			avatars = Array.isArray(avList) ? avList : [];

			try {
				const detail = await api.get<{
					email?: string;
					department?: string;
					phone?: string;
					banner?: Partial<ProfileBanner>;
				}>(`/api/v1/user_profile/${me.id}`);
				const resolvedEmail = detail?.email ?? me.email ?? '';
				const resolvedDepartment = detail?.department ?? me.department ?? '';
				const resolvedPhone = detail?.phone ?? me.phone ?? '';
				profile = {
					...me,
					email: resolvedEmail,
					department: resolvedDepartment,
					phone: resolvedPhone
				};
				email = resolvedEmail;
				department = resolvedDepartment;
				phone = resolvedPhone;
				const nextBanner = normalizeBanner(detail?.banner);
				savedBanner = nextBanner;
				banner = { ...nextBanner };
			} catch {
				// Keep current banner/fields if lookup fails
			}
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat profil.';
		} finally {
			if (!silent) loading = false;
		}
	}

	function handleBannerFileChange(event: Event) {
		const input = event.currentTarget as HTMLInputElement;
		const file = input.files?.[0];
		if (!file) return;

		errorMessage = null;
		if (!['image/png', 'image/jpeg', 'image/webp'].includes(file.type)) {
			errorMessage = 'Format gambar harus PNG, JPG, atau WebP.';
			input.value = '';
			return;
		}
		if (file.size > MAX_BANNER_UPLOAD_BYTES) {
			errorMessage = 'Ukuran gambar banner maksimal 1 MB.';
			input.value = '';
			return;
		}

		compressingBanner = true;
		const reader = new FileReader();
		reader.onerror = () => {
			errorMessage = 'Gagal membaca file gambar.';
			compressingBanner = false;
		};
		reader.onload = () => {
			cropModalSrc = String(reader.result);
			compressingBanner = false;
		};
		reader.readAsDataURL(file);
		input.value = '';
	}

	function handleCropApply(croppedDataUrl: string) {
		banner = { mode: 'image', preset: banner.preset, image: croppedDataUrl };
		cropModalSrc = null;
		errorMessage = null;
	}

	function selectBannerPreset(presetKey: (typeof BANNER_PRESETS)[number]['key']) {
		banner = { mode: 'preset', preset: presetKey, image: '' };
		errorMessage = null;
	}

	function resizeImageToDataUrl(file: File, maxSize: number): Promise<string> {
		return new Promise((resolve, reject) => {
			const reader = new FileReader();
			reader.onload = () => {
				const img = new Image();
				img.onload = () => {
					const canvas = document.createElement('canvas');
					let w = img.width;
					let h = img.height;
					if (w > maxSize || h > maxSize) {
						if (w >= h) {
							h = Math.round((h * maxSize) / w);
							w = maxSize;
						} else {
							w = Math.round((w * maxSize) / h);
							w = maxSize;
						}
					}
					canvas.width = w;
					canvas.height = h;
					const ctx = canvas.getContext('2d');
					if (!ctx) return reject(new Error('Canvas context unavailable'));
					ctx.drawImage(img, 0, 0, w, h);
					resolve(canvas.toDataURL('image/png'));
				};
				img.onerror = () => reject(new Error('File gambar tidak valid'));
				img.src = String(reader.result);
			};
			reader.onerror = () => reject(new Error('Gagal membaca file'));
			reader.readAsDataURL(file);
		});
	}

	async function handleFileChange(event: Event) {
		const input = event.currentTarget as HTMLInputElement;
		const file = input.files?.[0];
		if (!file) return;

		uploadingAvatar = true;
		errorMessage = null;
		try {
			const [avatarFull, avatarResize] = await Promise.all([
				resizeImageToDataUrl(file, 800),
				resizeImageToDataUrl(file, 200)
			]);

			await api.post('/api/v1/users/avatar', {
				avatar_full: avatarFull,
				avatar_resize: avatarResize
			});

			await auth.checkSession();
			await loadProfile(true);
			showSuccess('Foto profil berhasil diperbarui');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengunggah foto profil.';
		} finally {
			uploadingAvatar = false;
			input.value = '';
		}
	}

	async function setDefaultAvatar(id: number) {
		errorMessage = null;
		try {
			await api.post('/api/v1/users/avatar/set', { id });
			await auth.checkSession();
			await loadProfile(true);
			showSuccess('Foto profil utama diperbarui');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengganti foto profil.';
		}
	}

	async function deleteAvatar(id: number) {
		errorMessage = null;
		try {
			await api.delete(`/api/v1/users/avatar?id=${id}`);
			await auth.checkSession();
			await loadProfile(true);
			showSuccess('Foto profil dihapus');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menghapus foto profil.';
		}
	}

	async function handleSaveProfile(event: SubmitEvent) {
		event.preventDefault();
		if (!profile) return;

		savingProfile = true;
		errorMessage = null;
		try {
			const parsed = profileUpdateSchema.safeParse({
				firstname,
				lastname,
				email,
				department,
				phone,
				password: newPassword
			});
			if (!parsed.success) {
				errorMessage = parsed.error.issues[0]?.message ?? 'Data profil tidak valid.';
				savingProfile = false;
				return;
			}
			const payload: Record<string, unknown> = {
				firstname: parsed.data.firstname,
				lastname: parsed.data.lastname,
				email: parsed.data.email,
				department: parsed.data.department,
				phone: parsed.data.phone,
				banner: {
					mode: banner.mode,
					preset: banner.preset,
					image: banner.mode === 'image' && banner.image.startsWith('data:') ? banner.image : ''
				}
			};
			if (parsed.data.password && parsed.data.password.trim()) {
				payload.password = parsed.data.password;
			}

			const updated = await api.put<ZammadUser & { banner?: Partial<ProfileBanner> }>(
				'/api/v1/profile',
				payload
			);
			newPassword = '';
			if (updated) {
				profile = {
					...profile,
					firstname: updated.firstname ?? parsed.data.firstname,
					lastname: updated.lastname ?? parsed.data.lastname,
					email: updated.email ?? parsed.data.email,
					department: updated.department ?? parsed.data.department,
					phone: updated.phone ?? parsed.data.phone
				};
				firstname = profile.firstname ?? '';
				lastname = profile.lastname ?? '';
				email = profile.email ?? '';
				department = profile.department ?? '';
				phone = profile.phone ?? '';
			}
			if (updated?.banner) {
				const nextBanner = normalizeBanner(updated.banner);
				savedBanner = nextBanner;
				banner = { ...nextBanner };
			} else {
				savedBanner = { ...banner };
			}
			clearHoverCardCache(profile.id);
			await auth.checkSession();
			showSuccess('Perubahan profil berhasil disimpan');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan profil.';
		} finally {
			savingProfile = false;
		}
	}

	onMount(() => {
		void loadProfile();
	});
</script>

<svelte:head>
	<title>{i18n.t('profile.title')} — {branding.config.app_name}</title>
</svelte:head>

<div class="mx-auto max-w-5xl space-y-5">
	<!-- Page Heading -->
	<div class="flex flex-wrap items-center justify-between gap-3">
		<div>
			<h2 class="text-2xl font-bold tracking-tight">{i18n.t('profile.title')}</h2>
			<p class="text-sm text-muted-foreground">
				{i18n.t('profile.subtitle')}
			</p>
		</div>
	</div>

	{#if errorMessage}
		<div
			role="alert"
			class="flex items-center gap-2 rounded-xl border border-destructive/30 bg-destructive/10 px-4 py-3 text-sm text-destructive"
		>
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	{#if loading}
		<div class="rounded-2xl border bg-card p-6">
			<div class="flex items-center gap-5">
				<Skeleton class="size-20 rounded-full" />
				<div class="flex-1 space-y-2.5">
					<Skeleton class="h-5 w-48" />
					<Skeleton class="h-4 w-72" />
				</div>
				<Skeleton class="h-9 w-36" />
			</div>
		</div>
		<div class="grid gap-5 @3xl:grid-cols-12">
			<div class="space-y-4 rounded-2xl border bg-card p-6 @3xl:col-span-7">
				<Skeleton class="h-5 w-40" />
				<div class="grid gap-4 @lg:grid-cols-2">
					<Skeleton class="h-10 w-full" />
					<Skeleton class="h-10 w-full" />
				</div>
				<Skeleton class="h-10 w-full" />
				<Skeleton class="h-10 w-full" />
			</div>
			<div class="space-y-4 rounded-2xl border bg-card p-6 @3xl:col-span-5">
				<Skeleton class="h-5 w-40" />
				<Skeleton class="h-10 w-full" />
				<Skeleton class="h-20 w-full" />
			</div>
		</div>
	{:else if profile}
		{@const RoleIcon = roleMeta.icon}
		<!-- Top Identity Card (Full-Card Banner) -->
		<section
			class="animate-brisk-fade-up relative overflow-hidden rounded-2xl border bg-card"
			style={bannerStyle}
		>
			{#if banner.mode === 'preset' && banner.preset === 'default'}
				<svg
					class="pointer-events-none absolute top-0 right-0 h-full w-72 opacity-60 dark:opacity-25"
					style="mask-image: radial-gradient(circle at 100% 35%, black 0%, transparent 72%); -webkit-mask-image: radial-gradient(circle at 100% 35%, black 0%, transparent 72%);"
					aria-hidden="true"
				>
					<defs>
						<pattern id="profile-hc" width="44" height="76.2" patternUnits="userSpaceOnUse">
							<path
								d="M22 0V12.7L44 25.4V50.8L22 63.5V76.2M0 25.4L22 12.7M0 50.8L22 63.5"
								fill="none"
								stroke="currentColor"
								stroke-width="1"
							/>
						</pattern>
					</defs>
					<rect width="100%" height="100%" fill="url(#profile-hc)" class="text-border" />
				</svg>
			{:else if bannerDark}
				<div
					class="pointer-events-none absolute inset-0 bg-gradient-to-r from-black/75 via-black/45 to-black/35"
					aria-hidden="true"
				></div>
			{/if}

			<div class="relative z-10 p-6">
				<div class="flex flex-col gap-5 @2xl:flex-row @2xl:items-center @2xl:justify-between">
					<div class="flex min-w-0 items-center gap-4">
						<!-- Clickable Avatar + Camera Badge (no hover scale) -->
						<div class="relative shrink-0">
							<button
								type="button"
								disabled={uploadingAvatar}
								onclick={() => fileInput?.click()}
								title="Klik untuk mengganti foto profil"
								class="relative flex size-20 items-center justify-center overflow-hidden rounded-full border-3 {bannerDark
									? 'border-white/80'
									: 'border-border'} bg-muted text-xl font-bold text-primary shadow-md transition-colors hover:border-primary/70 focus-visible:ring-2 focus-visible:ring-primary focus-visible:outline-none"
							>
								{#if profile.image}
									<img
										src="/api/v1/users/image/{profile.image}"
										alt={displayFullname}
										class="size-full object-cover"
									/>
								{:else}
									<span>{initials}</span>
								{/if}
							</button>
							<button
								type="button"
								disabled={uploadingAvatar}
								onclick={() => fileInput?.click()}
								aria-label="Upload foto profil"
								class="absolute -right-0.5 -bottom-0.5 flex size-7 items-center justify-center rounded-full border bg-card text-foreground shadow-xs transition-colors hover:border-primary/40 hover:text-primary"
							>
								<Camera class="size-3.5" />
							</button>
						</div>

						<div class="min-w-0 space-y-1.5">
							<div class="flex flex-wrap items-center gap-2">
								<h3
									class="truncate text-xl font-bold tracking-tight {bannerDark
										? 'text-white drop-shadow-xs'
										: 'text-foreground'}"
								>
									{displayFullname}
								</h3>
								<span
									class="inline-flex items-center gap-1.5 rounded-md border px-2.5 py-0.5 text-xs font-medium {bannerDark
										? 'border-white/25 bg-black/35 text-white backdrop-blur-md'
										: 'bg-background text-foreground/85'}"
								>
									<RoleIcon class="size-3.5 {bannerDark ? 'text-amber-300' : 'text-primary'}" />
									{roleMeta.label}
								</span>
							</div>

							<div
								class="flex flex-wrap items-center gap-x-4 gap-y-1 text-xs {bannerDark
									? 'text-white/85'
									: 'text-muted-foreground'}"
							>
								<span class="inline-flex items-center gap-1.5">
									<Mail class="size-3.5 opacity-80" />
									{email || '-'}
								</span>
								{#if profile.login && profile.login !== email}
									<span class="inline-flex items-center gap-1">
										<AtSign class="size-3.5 opacity-80" />
										{profile.login}
									</span>
								{/if}
								{#if department.trim()}
									<span class="inline-flex items-center gap-1.5">
										<Building class="size-3.5 opacity-80" />
										{department.trim()}
									</span>
								{/if}
								{#if phone.trim()}
									<span class="inline-flex items-center gap-1.5">
										<Phone class="size-3.5 opacity-80" />
										{phone.trim()}
									</span>
								{/if}
							</div>
						</div>
					</div>

					<!-- Right Actions & Staff Rating Pill -->
					<div class="flex shrink-0 flex-wrap items-center gap-2">
						{#if auth.isAgent}
							<a
								href="/ratings"
								class="inline-flex items-center gap-2 rounded-xl border px-3 py-2 text-xs transition-colors {bannerDark
									? 'border-white/25 bg-black/35 text-white backdrop-blur-md hover:bg-black/50'
									: 'bg-background hover:border-primary/40 hover:bg-accent/50'}"
							>
								<Star class="size-4 fill-amber-400 text-amber-500" />
								<div>
									<div class="font-bold">
										{Number(profile.average_rating ?? 0).toFixed(1)}
										<span class="font-normal opacity-75">/ 5.0</span>
									</div>
									<div class="text-[11px] opacity-75">
										{profile.total_ratings ?? 0} ulasan
									</div>
								</div>
								<ArrowUpRight class="size-3.5 opacity-75" />
							</a>
						{/if}

						<input
							bind:this={fileInput}
							type="file"
							accept="image/png,image/jpeg,image/webp"
							onchange={handleFileChange}
							class="hidden"
						/>
						<input
							bind:this={bannerFileInput}
							type="file"
							accept="image/png,image/jpeg,image/webp"
							onchange={handleBannerFileChange}
							class="hidden"
						/>

						<Button
							type="button"
							variant="outline"
							size="sm"
							disabled={uploadingAvatar}
							onclick={() => fileInput?.click()}
							class="h-9 {bannerDark
								? 'border-white/25 bg-black/35 text-white backdrop-blur-md hover:bg-black/50 hover:text-white'
								: 'bg-card'}"
						>
							<ImagePlus class="mr-2 size-4 {bannerDark ? 'text-white' : 'text-primary'}" />
							{uploadingAvatar ? i18n.t('profile.uploading') : i18n.t('profile.changePhoto')}
						</Button>

						<Button
							type="button"
							variant="outline"
							size="sm"
							onclick={() => (showBannerPicker = !showBannerPicker)}
							class="h-9 {bannerDark
								? 'border-white/25 bg-black/35 text-white backdrop-blur-md hover:bg-black/50 hover:text-white'
								: 'bg-card'}"
						>
							<Palette class="mr-2 size-4 {bannerDark ? 'text-white' : 'text-primary'}" />
							{showBannerPicker ? i18n.t('profile.closeBanner') : i18n.t('profile.customizeBanner')}
						</Button>
					</div>
				</div>

				<!-- Expandable Banner Picker (smooth slide expand/collapse) -->
				{#if showBannerPicker}
					<div
						in:slide={{ duration: 280, easing: cubicOut }}
						out:slide={{ duration: 220, easing: cubicOut }}
						class="overflow-hidden"
					>
						<div
							in:fade={{ duration: 220, delay: 40 }}
							out:fade={{ duration: 120 }}
							class="mt-5 space-y-3 rounded-xl border bg-card/95 p-4 text-card-foreground shadow-sm backdrop-blur-md"
						>
						<div class="flex flex-wrap items-center justify-between gap-2">
							<div>
								<p class="text-xs font-semibold text-foreground">Tema Banner Kartu Profil</p>
								<p class="text-[11px] text-muted-foreground">
									Ditampilkan memenuhi kartu profil Anda dan saat orang lain mengarahkan kursor ke foto profil Anda.
								</p>
							</div>
							<div class="flex items-center gap-2">
								<Button
									type="button"
									variant="outline"
									size="sm"
									disabled={compressingBanner}
									onclick={() => bannerFileInput?.click()}
									class="h-8 text-xs"
								>
									<ImagePlus class="mr-1.5 size-3.5 text-primary" />
									{compressingBanner ? 'Membuka...' : 'Upload & Crop (maks 1 MB)'}
								</Button>
								{#if banner.mode === 'image'}
									<Button
										type="button"
										variant="ghost"
										size="sm"
										onclick={() => selectBannerPreset('default')}
										class="h-8 text-xs text-muted-foreground hover:text-destructive"
									>
										Hapus Gambar
									</Button>
								{/if}
							</div>
						</div>

						<div class="grid grid-cols-4 gap-2.5 sm:grid-cols-8">
							{#each BANNER_PRESETS as preset (preset.key)}
								{@const selected = banner.mode === 'preset' && banner.preset === preset.key}
								<button
									type="button"
									onclick={() => selectBannerPreset(preset.key)}
									class="group flex flex-col items-center gap-1 rounded-lg border p-1 transition-colors {selected
										? 'border-primary bg-primary/5 ring-2 ring-primary/25'
										: 'border-border hover:border-primary/40'}"
								>
									<span
										class="flex h-8 w-full items-center justify-center rounded-md border border-black/10"
										style="background: {preset.background};"
									>
										{#if selected}
											<Check class="size-3.5 {preset.isDark ? 'text-white' : 'text-primary'}" />
										{/if}
									</span>
									<span class="truncate text-[10px] font-medium text-foreground">{preset.label}</span>
								</button>
							{/each}
						</div>

						{#if bannerDirty}
							<p class="text-[11px] font-medium text-primary">
								Pratinjau aktif — klik <strong>Simpan Perubahan</strong> di bawah untuk menerapkan banner.
							</p>
						{/if}
						</div>
					</div>
				{/if}

				{#if avatars.length > 1}
					<div
						class="mt-5 flex flex-wrap items-center gap-3 border-t pt-4 {bannerDark
							? 'border-white/20'
							: ''}"
					>
						<span
							class="text-xs font-medium {bannerDark
								? 'text-white/85'
								: 'text-muted-foreground'}"
						>
							Riwayat Avatar:
						</span>
						<div class="flex flex-wrap items-center gap-2">
							{#each avatars as av (av.id)}
								<div class="group relative">
									<button
										type="button"
										onclick={() => setDefaultAvatar(av.id)}
										title={av.default ? 'Avatar aktif' : 'Gunakan avatar ini'}
										class="size-10 overflow-hidden rounded-full border-2 transition-colors {av.default
											? 'border-primary ring-2 ring-primary/25'
											: bannerDark
												? 'border-white/40 opacity-85 hover:border-white hover:opacity-100'
												: 'border-border opacity-75 hover:border-primary/50 hover:opacity-100'}"
									>
										<img
											src="/api/v1/users/image/{av.store_hash}"
											alt="Avatar"
											class="size-full object-cover"
										/>
									</button>
									{#if av.deletable && !av.default}
										<button
											type="button"
											onclick={() => deleteAvatar(av.id)}
											title="Hapus avatar"
											class="absolute -top-1 -right-1 hidden size-4.5 items-center justify-center rounded-full border bg-card text-muted-foreground shadow-xs hover:text-destructive group-hover:flex"
										>
											<Trash2 class="size-2.5" />
										</button>
									{/if}
								</div>
							{/each}
						</div>
					</div>
				{/if}
			</div>
		</section>

		<!-- Two-Column Profile & Security Form -->
		<form onsubmit={handleSaveProfile} class="animate-brisk-fade-up grid gap-5 @3xl:grid-cols-12">
			<!-- Left (7 cols): Personal & Contact Information -->
			<section class="space-y-4 rounded-2xl border bg-card p-6 @3xl:col-span-7">
				<div class="flex items-center gap-2.5 border-b pb-3.5">
					<div
						class="flex size-8 items-center justify-center rounded-lg border border-primary/20 bg-accent text-primary"
					>
						<UserCog class="size-4" />
					</div>
					<div>
						<h3 class="text-sm font-semibold text-foreground">{i18n.t('profile.personalTitle')}</h3>
						<p class="text-xs text-muted-foreground">
							{i18n.t('profile.personalDesc')}
						</p>
					</div>
				</div>

				<div class="grid gap-4 @lg:grid-cols-2">
					<div class="space-y-1.5">
						<Label for="pf-fn" class="text-xs font-medium">{i18n.t('profile.firstName')}</Label>
						<div class="relative">
							<UserRound
								class="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground"
							/>
							<Input
								id="pf-fn"
								bind:value={firstname}
								maxlength={10}
								required
								disabled={savingProfile}
								class="pl-9"
							/>
						</div>
					</div>

					<div class="space-y-1.5">
						<Label for="pf-ln" class="text-xs font-medium">{i18n.t('profile.lastName')}</Label>
						<div class="relative">
							<UserRound
								class="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground"
							/>
							<Input id="pf-ln" bind:value={lastname} maxlength={20} disabled={savingProfile} class="pl-9" />
						</div>
					</div>
				</div>

				<div class="space-y-1.5">
					<Label for="pf-em" class="text-xs font-medium">{i18n.t('profile.email')}</Label>
					<div class="relative">
						<Mail
							class="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground"
						/>
						<Input
							id="pf-em"
							type="email"
							bind:value={email}
							maxlength={30}
							required
							disabled={savingProfile}
							class="pl-9"
						/>
					</div>
				</div>

				<div class="grid gap-4 @lg:grid-cols-2">
					<div class="space-y-1.5">
						<Label for="pf-dp" class="text-xs font-medium">{i18n.t('profile.department')}</Label>
						<div class="relative">
							<Building
								class="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground"
							/>
							<Input
								id="pf-dp"
								bind:value={department}
								maxlength={30}
								placeholder="Contoh: Divisi Infrastruktur"
								disabled={savingProfile}
								class="pl-9"
							/>
						</div>
					</div>

					<div class="space-y-1.5">
						<Label for="pf-ph" class="text-xs font-medium">{i18n.t('profile.phone')}</Label>
						<div class="relative">
							<Phone
								class="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground"
							/>
							<Input
								id="pf-ph"
								type="tel"
								bind:value={phone}
								maxlength={16}
								oninput={(e) => {
									const cleaned = e.currentTarget.value.replace(/[^0-9+\-\s]/g, '').slice(0, 16);
									phone = cleaned;
									e.currentTarget.value = cleaned;
								}}
								placeholder="Contoh: 0812..."
								disabled={savingProfile}
								class="pl-9"
							/>
						</div>
					</div>
				</div>
			</section>

			<!-- Right (5 cols): Password & Save Panel -->
			<section class="flex flex-col justify-between space-y-5 rounded-2xl border bg-card p-6 @3xl:col-span-5">
				<div class="space-y-4">
					<div class="flex items-center gap-2.5 border-b pb-3.5">
						<div
							class="flex size-8 items-center justify-center rounded-lg border bg-background text-foreground"
						>
							<KeyRound class="size-4 text-primary" />
						</div>
						<div>
							<h3 class="text-sm font-semibold text-foreground">{i18n.t('profile.securityTitle')}</h3>
							<p class="text-xs text-muted-foreground">
								{i18n.t('profile.securityDesc')}
							</p>
						</div>
					</div>

					<div class="space-y-1.5">
						<Label for="pf-pw" class="text-xs font-medium">{i18n.t('profile.newPassword')}</Label>
						<div class="relative">
							<Lock
								class="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground"
							/>
							<Input
								id="pf-pw"
								type={showPassword ? 'text' : 'password'}
								autocomplete="new-password"
								bind:value={newPassword}
								placeholder={i18n.t('profile.keepPasswordPlaceholder')}
								disabled={savingProfile}
								class="pr-9 pl-9"
							/>
							<button
								type="button"
								onclick={() => (showPassword = !showPassword)}
								aria-label={showPassword ? 'Sembunyikan sandi' : 'Lihat sandi'}
								class="absolute top-1/2 right-2.5 -translate-y-1/2 text-muted-foreground hover:text-foreground"
							>
								{#if showPassword}
									<EyeOff class="size-4" />
								{:else}
									<Eye class="size-4" />
								{/if}
							</button>
						</div>
					</div>

					<div class="space-y-1.5 rounded-xl border bg-background p-3.5 text-xs">
						<p class="mb-2 text-[11px] font-semibold text-foreground">{i18n.t('profile.passwordRulesTitle')}</p>
						{#each PASSWORD_RULES as rule (rule.key)}
							{@const passed = newPassword.length > 0 && rule.test(newPassword)}
							<div class="flex items-center gap-2">
								<Check
									class="size-3.5 shrink-0 {passed
										? 'text-emerald-600 dark:text-emerald-400'
										: 'text-muted-foreground/50'}"
								/>
								<span
									class={passed
										? 'font-medium text-emerald-700 dark:text-emerald-300'
										: 'text-muted-foreground'}
								>
									{rule.label}
								</span>
							</div>
						{/each}
					</div>
				</div>

				<div class="flex items-center justify-end gap-2 border-t pt-4">
					{#if isDirty}
						<Button
							type="button"
							variant="outline"
							size="sm"
							onclick={resetForm}
							disabled={savingProfile}
						>
							<RotateCcw class="mr-1.5 size-3.5" />
							{i18n.t('common.cancel')}
						</Button>
					{/if}
					<Button
						type="submit"
						size="sm"
						disabled={savingProfile || !isDirty}
						class="min-w-36 font-semibold"
					>
						<Save class="mr-2 size-4" />
						{savingProfile ? i18n.t('common.saving') : isDirty ? i18n.t('common.saveChanges') : i18n.t('common.saved')}
					</Button>
				</div>
			</section>
		</form>
	{/if}
</div>

{#if cropModalSrc}
	<BannerCropModal
		src={cropModalSrc}
		onCancel={() => (cropModalSrc = null)}
		onApply={handleCropApply}
	/>
{/if}
