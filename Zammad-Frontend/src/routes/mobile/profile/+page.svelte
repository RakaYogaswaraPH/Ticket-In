<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { fly, slide, fade } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { profileUpdateSchema } from '#lib/schemas/security.js';
	import type { ZammadUser } from '#lib/types/zammad.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import {
		Camera,
		AlertCircle,
		CheckCircle2,
		ChevronDown,
		Eye,
		EyeOff,
		KeyRound,
		Star,
		Trash2,
		ShieldCheck,
		X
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

	let firstname = $state('');
	let lastname = $state('');
	let email = $state('');
	let department = $state('');
	let phone = $state('');
	let newPassword = $state('');

	let passwordOpen = $state(false);
	let showPassword = $state(false);
	let saving = $state(false);
	let uploading = $state(false);
	let errorMessage = $state<string | null>(null);
	let successMessage = $state<string | null>(null);
	let successTimer: ReturnType<typeof setTimeout> | null = null;
	let fileInput: HTMLInputElement | undefined = $state();

	function showSuccess(msg: string) {
		if (successTimer) clearTimeout(successTimer);
		successMessage = msg;
		successTimer = setTimeout(() => {
			successMessage = null;
			successTimer = null;
		}, 3000);
	}

	const displayFullname = $derived.by(() => {
		const joined = [firstname.trim(), lastname.trim()].filter(Boolean).join(' ');
		return joined || profile?.fullname || auth.displayName || 'Pengguna';
	});

	const initials = $derived.by(() => {
		return (
			displayFullname
				.split(' ')
				.map((part) => part[0])
				.filter(Boolean)
				.slice(0, 2)
				.join('')
				.toUpperCase() || 'U'
		);
	});

	const roleText = $derived(
		auth.isAdmin ? 'Administrator' : auth.isAgent ? 'Petugas Layanan' : 'Pelanggan'
	);

	const isDirty = $derived.by(() => {
		if (!profile) return false;
		return (
			firstname.trim() !== (profile.firstname ?? '').trim() ||
			lastname.trim() !== (profile.lastname ?? '').trim() ||
			email.trim() !== (profile.email ?? '').trim() ||
			department.trim() !== (profile.department ?? '').trim() ||
			phone.trim() !== (profile.phone ?? '').trim() ||
			newPassword.trim().length > 0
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
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat data profil.';
		} finally {
			if (!silent) loading = false;
		}
	}

	function resizeImage(file: File, maxSize: number): Promise<string> {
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
							h = maxSize;
						}
					}
					canvas.width = w;
					canvas.height = h;
					const ctx = canvas.getContext('2d');
					if (!ctx) return reject(new Error('Canvas error'));
					ctx.drawImage(img, 0, 0, w, h);
					resolve(canvas.toDataURL('image/png'));
				};
				img.onerror = () => reject(new Error('Gambar tidak valid'));
				img.src = String(reader.result);
			};
			reader.readAsDataURL(file);
		});
	}

	async function handlePhoto(event: Event) {
		const input = event.currentTarget as HTMLInputElement;
		const file = input.files?.[0];
		if (!file) return;
		uploading = true;
		errorMessage = null;
		try {
			const [avatarFull, avatarResize] = await Promise.all([
				resizeImage(file, 800),
				resizeImage(file, 200)
			]);
			await api.post('/api/v1/users/avatar', {
				avatar_full: avatarFull,
				avatar_resize: avatarResize
			});
			await auth.checkSession();
			await loadProfile(true);
			showSuccess('Foto profil diperbarui');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengunggah foto.';
		} finally {
			uploading = false;
			input.value = '';
		}
	}

	async function selectAvatar(id: number) {
		errorMessage = null;
		try {
			await api.post('/api/v1/users/avatar/set', { id });
			await auth.checkSession();
			await loadProfile(true);
			showSuccess('Foto profil diganti');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengganti foto.';
		}
	}

	async function removeAvatar(id: number) {
		errorMessage = null;
		try {
			await api.delete(`/api/v1/users/avatar?id=${id}`);
			await auth.checkSession();
			await loadProfile(true);
			showSuccess('Foto dihapus');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menghapus foto.';
		}
	}

	async function handleSave(event: SubmitEvent) {
		event.preventDefault();
		errorMessage = null;

		const parsed = profileUpdateSchema.safeParse({
			firstname,
			lastname,
			email,
			department,
			phone,
			password: newPassword
		});
		if (!parsed.success) {
			errorMessage = parsed.error.issues[0]?.message ?? 'Data tidak valid.';
			return;
		}

		saving = true;
		try {
			const payload: Record<string, unknown> = {
				firstname: parsed.data.firstname,
				lastname: parsed.data.lastname,
				email: parsed.data.email,
				department: parsed.data.department,
				phone: parsed.data.phone
			};
			if (parsed.data.password?.trim()) {
				payload.password = parsed.data.password;
			}
			await api.put('/api/v1/profile', payload);
			newPassword = '';
			passwordOpen = false;
			await auth.checkSession();
			await loadProfile(true);
			showSuccess('Perubahan profil disimpan');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan profil.';
		} finally {
			saving = false;
		}
	}

	onMount(() => {
		void loadProfile();
		return () => {
			if (successTimer) clearTimeout(successTimer);
		};
	});
</script>

<svelte:head>
	<title>Profil — {branding.config.app_name}</title>
</svelte:head>

{#if successMessage}
	<div
		transition:fly={{ y: 12, duration: 220, easing: cubicOut }}
		role="status"
		class="fixed inset-x-4 bottom-[calc(5.25rem+env(safe-area-inset-bottom))] z-40 mx-auto flex max-w-sm items-center justify-between gap-2 rounded-2xl border border-emerald-500/30 bg-emerald-50/95 px-4 py-3 text-xs font-semibold text-emerald-800 shadow-lg shadow-emerald-950/10 backdrop-blur-xl dark:bg-emerald-950/90 dark:text-emerald-200"
	>
		<div class="flex items-center gap-2">
			<CheckCircle2 class="size-4 shrink-0 text-emerald-600 dark:text-emerald-400" />
			<span>{successMessage}</span>
		</div>
		<button
			type="button"
			onclick={() => (successMessage = null)}
			aria-label="Tutup"
			class="rounded-full p-1 text-emerald-700/70 hover:text-emerald-900 dark:text-emerald-300/70"
		>
			<X class="size-3.5" />
		</button>
	</div>
{/if}

<div class="mx-auto max-w-md space-y-4 pb-2">
	{#if errorMessage}
		<div
			transition:fade={{ duration: 150 }}
			role="alert"
			class="flex items-center gap-2 rounded-2xl border border-destructive/25 bg-destructive/10 px-3.5 py-3 text-xs font-medium text-destructive"
		>
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	{#if loading}
		<div class="rounded-3xl border border-border/70 bg-card p-5">
			<div class="flex flex-col items-center gap-3">
				<Skeleton class="size-20 rounded-full" />
				<Skeleton class="h-5 w-40" />
				<Skeleton class="h-3.5 w-48" />
			</div>
		</div>
		<div class="space-y-3 rounded-2xl border border-border/70 bg-card p-4">
			<Skeleton class="h-10 w-full" />
			<Skeleton class="h-10 w-full" />
			<Skeleton class="h-10 w-full" />
		</div>
	{:else}
		<!-- Brand-Tinted Profile Hero -->
		<section
			class="relative overflow-hidden rounded-3xl border border-border/70 bg-card shadow-[0_2px_10px_-4px_rgba(0,0,0,0.06)]"
		>
			<div
				class="h-16 w-full"
				style="background: linear-gradient(135deg, color-mix(in oklch, var(--primary) 24%, var(--card)) 0%, color-mix(in oklch, var(--primary) 7%, var(--card)) 60%, var(--card) 100%);"
				aria-hidden="true"
			></div>

			<div class="-mt-10 px-5 pb-5">
				<div class="flex flex-col items-center text-center">
					<div class="relative">
						<button
							type="button"
							disabled={uploading}
							onclick={() => fileInput?.click()}
							aria-label="Ubah foto profil"
							class="group relative flex size-20 items-center justify-center overflow-hidden rounded-full border-4 border-card bg-muted text-xl font-bold text-primary shadow-md focus-visible:ring-2 focus-visible:ring-primary focus-visible:outline-none active:scale-95"
						>
							{#if profile?.image}
								<img
									src="/api/v1/users/image/{profile.image}"
									alt={displayFullname}
									class="size-full object-cover transition-opacity group-active:opacity-80"
								/>
							{:else}
								<span>{initials}</span>
							{/if}
						</button>
						<button
							type="button"
							disabled={uploading}
							onclick={() => fileInput?.click()}
							aria-label="Pilih foto"
							class="absolute right-0 bottom-0 flex size-8 items-center justify-center rounded-full border-2 border-card bg-primary text-primary-foreground shadow-sm transition-transform hover:scale-105 active:scale-95"
						>
							<Camera class="size-3.5" />
						</button>
					</div>

					<h1 class="mt-3 text-lg font-bold tracking-tight text-foreground">
						{displayFullname}
					</h1>
					<p class="mt-0.5 text-xs text-muted-foreground">
						{email || profile?.login || '-'}
					</p>

					<div class="mt-3 flex flex-wrap items-center justify-center gap-1.5">
						<span
							class="inline-flex items-center gap-1 rounded-full bg-primary/10 px-2.5 py-1 text-[11px] font-semibold text-primary"
						>
							<ShieldCheck class="size-3" />
							{roleText}
						</span>
						{#if department.trim()}
							<span class="rounded-full bg-muted px-2.5 py-1 text-[11px] font-medium text-muted-foreground">
								{department.trim()}
							</span>
						{/if}
						{#if auth.isAgent && (profile?.total_ratings ?? 0) > 0}
							<span
								class="inline-flex items-center gap-1 rounded-full bg-amber-500/12 px-2.5 py-1 text-[11px] font-semibold text-amber-700 dark:text-amber-300"
							>
								<Star class="size-3 fill-amber-400 text-amber-500" />
								{Number(profile?.average_rating ?? 0).toFixed(1)}
							</span>
						{/if}
					</div>
				</div>

				<input
					bind:this={fileInput}
					type="file"
					accept="image/png,image/jpeg,image/webp"
					onchange={handlePhoto}
					class="hidden"
				/>

				{#if avatars.length > 1}
					<div class="mt-4 flex items-center justify-center gap-2.5 overflow-x-auto border-t border-border/60 pt-3.5">
						{#each avatars as av (av.id)}
							<div class="relative shrink-0">
								<button
									type="button"
									onclick={() => selectAvatar(av.id)}
									aria-label="Gunakan foto ini"
									class="size-10 overflow-hidden rounded-full border-2 transition-all active:scale-95 {av.default
										? 'border-primary ring-2 ring-primary/20'
										: 'border-transparent opacity-65 hover:opacity-100'}"
								>
									<img
										src="/api/v1/users/image/{av.store_hash}"
										alt="Riwayat avatar"
										class="size-full object-cover"
									/>
								</button>
								{#if av.deletable && !av.default}
									<button
										type="button"
										onclick={() => removeAvatar(av.id)}
										aria-label="Hapus foto lama"
										class="absolute -top-1 -right-1 flex size-5 items-center justify-center rounded-full border border-border bg-card text-muted-foreground shadow-2xs hover:text-destructive"
									>
										<Trash2 class="size-2.5" />
									</button>
								{/if}
							</div>
						{/each}
					</div>
				{/if}
			</div>
		</section>

		<!-- Grouped Inset Form (Clean Native Feel) -->
		<form onsubmit={handleSave} class="space-y-4">
			<div>
				<p class="mb-1.5 px-3 text-[11px] font-semibold tracking-wider text-muted-foreground uppercase">
					Data Diri
				</p>
				<section class="divide-y divide-border/60 overflow-hidden rounded-2xl border border-border/70 bg-card shadow-[0_1px_2px_rgba(0,0,0,0.03)]">
					<div class="grid grid-cols-1 divide-y divide-border/60 sm:grid-cols-2 sm:divide-x sm:divide-y-0">
						<label class="block px-4 py-2.5 transition-colors focus-within:bg-muted/35">
							<span class="block text-[10px] font-semibold tracking-wide text-muted-foreground uppercase">
								Nama Depan
							</span>
							<input
								id="mp-fn"
								type="text"
								bind:value={firstname}
								required
								disabled={saving}
								class="mt-0.5 h-8 w-full bg-transparent text-[14px] font-medium text-foreground placeholder:text-muted-foreground/60 focus:outline-none disabled:opacity-50"
							/>
						</label>
						<label class="block px-4 py-2.5 transition-colors focus-within:bg-muted/35">
							<span class="block text-[10px] font-semibold tracking-wide text-muted-foreground uppercase">
								Nama Belakang
							</span>
							<input
								id="mp-ln"
								type="text"
								bind:value={lastname}
								placeholder="Opsional"
								disabled={saving}
								class="mt-0.5 h-8 w-full bg-transparent text-[14px] font-medium text-foreground placeholder:text-muted-foreground/60 focus:outline-none disabled:opacity-50"
							/>
						</label>
					</div>

					<label class="block px-4 py-2.5 transition-colors focus-within:bg-muted/35">
						<span class="block text-[10px] font-semibold tracking-wide text-muted-foreground uppercase">
							Alamat Email
						</span>
						<input
							id="mp-em"
							type="email"
							bind:value={email}
							required
							disabled={saving}
							class="mt-0.5 h-8 w-full bg-transparent text-[14px] font-medium text-foreground placeholder:text-muted-foreground/60 focus:outline-none disabled:opacity-50"
						/>
					</label>

					<div class="grid grid-cols-1 divide-y divide-border/60 sm:grid-cols-2 sm:divide-x sm:divide-y-0">
						<label class="block px-4 py-2.5 transition-colors focus-within:bg-muted/35">
							<span class="block text-[10px] font-semibold tracking-wide text-muted-foreground uppercase">
								Unit / Departemen
							</span>
							<input
								id="mp-dept"
								type="text"
								bind:value={department}
								placeholder="Opsional"
								disabled={saving}
								class="mt-0.5 h-8 w-full bg-transparent text-[14px] font-medium text-foreground placeholder:text-muted-foreground/60 focus:outline-none disabled:opacity-50"
							/>
						</label>
						<label class="block px-4 py-2.5 transition-colors focus-within:bg-muted/35">
							<span class="block text-[10px] font-semibold tracking-wide text-muted-foreground uppercase">
								No. Telepon
							</span>
							<input
								id="mp-ph"
								type="tel"
								bind:value={phone}
								placeholder="Opsional"
								disabled={saving}
								class="mt-0.5 h-8 w-full bg-transparent text-[14px] font-medium text-foreground placeholder:text-muted-foreground/60 focus:outline-none disabled:opacity-50"
							/>
						</label>
					</div>
				</section>
			</div>

			<!-- Security Section -->
			<div>
				<p class="mb-1.5 px-3 text-[11px] font-semibold tracking-wider text-muted-foreground uppercase">
					Keamanan
				</p>
				<section class="overflow-hidden rounded-2xl border border-border/70 bg-card shadow-[0_1px_2px_rgba(0,0,0,0.03)]">
					<button
						type="button"
						onclick={() => (passwordOpen = !passwordOpen)}
						class="flex min-h-13 w-full items-center justify-between px-4 py-3 text-left transition-colors active:bg-muted/40"
					>
						<div class="flex items-center gap-3">
							<span class="flex size-8 shrink-0 items-center justify-center rounded-xl bg-primary/10 text-primary">
								<KeyRound class="size-4" />
							</span>
							<div>
								<div class="text-[13px] font-semibold text-foreground">Ubah Kata Sandi</div>
								<div class="text-[11px] text-muted-foreground">
									{newPassword ? 'Kata sandi baru siap disimpan' : 'Perbarui kredensial masuk akun'}
								</div>
							</div>
						</div>
						<ChevronDown
							class="size-4 text-muted-foreground transition-transform duration-200 {passwordOpen
								? 'rotate-180'
								: ''}"
						/>
					</button>

					{#if passwordOpen}
						<div
							transition:slide={{ duration: 200, easing: cubicOut }}
							class="border-t border-border/60 px-4 pt-3 pb-4"
						>
							<label class="block text-[10px] font-semibold tracking-wide text-muted-foreground uppercase" for="mp-pw">
								Kata Sandi Baru
							</label>
							<div class="relative mt-1">
								<input
									id="mp-pw"
									type={showPassword ? 'text' : 'password'}
									autocomplete="new-password"
									bind:value={newPassword}
									placeholder="Minimal 8 karakter, huruf besar, angka & simbol"
									disabled={saving}
									class="h-11 w-full rounded-xl border border-border bg-muted/40 pr-11 pl-3 text-sm focus:border-primary/40 focus:bg-card focus:outline-none"
								/>
								<button
									type="button"
									onclick={() => (showPassword = !showPassword)}
									aria-label={showPassword ? 'Sembunyikan kata sandi' : 'Lihat kata sandi'}
									class="absolute inset-y-0 right-0 flex min-w-11 items-center justify-center text-muted-foreground hover:text-foreground"
								>
									{#if showPassword}
										<EyeOff class="size-4" />
									{:else}
										<Eye class="size-4" />
									{/if}
								</button>
							</div>
						</div>
					{/if}
				</section>
			</div>

			<!-- Action Bar -->
			{#if isDirty}
				<div
					transition:fly={{ y: 8, duration: 200, easing: cubicOut }}
					class="flex items-center gap-2 pt-1"
				>
					<Button
						type="button"
						variant="outline"
						onclick={resetForm}
						disabled={saving}
						class="h-11 rounded-2xl bg-card px-4 text-xs font-semibold"
					>
						Batal
					</Button>
					<Button
						type="submit"
						disabled={saving}
						class="h-11 flex-1 rounded-2xl text-xs font-semibold shadow-sm"
					>
						{saving ? 'Menyimpan...' : 'Simpan Perubahan'}
					</Button>
				</div>
			{/if}
		</form>
	{/if}
</div>
