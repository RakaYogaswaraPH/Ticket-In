<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { fly, slide } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { profileUpdateSchema } from '#lib/schemas/security.js';
	import type { ZammadUser } from '#lib/types/zammad.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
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

<!-- Floating Toast (tidak menggeser layout) -->
{#if successMessage}
	<div
		transition:fly={{ y: 10, duration: 220, easing: cubicOut }}
		role="status"
		class="fixed inset-x-4 bottom-18 z-40 mx-auto flex max-w-md items-center justify-between gap-2 rounded-xl border border-emerald-500/35 bg-emerald-50/95 px-3.5 py-2.5 text-xs font-medium text-emerald-800 shadow-md shadow-emerald-950/5 backdrop-blur-md dark:bg-emerald-950/90 dark:text-emerald-200"
	>
		<div class="flex items-center gap-2">
			<CheckCircle2 class="size-3.5 shrink-0 text-emerald-600 dark:text-emerald-400" />
			<span>{successMessage}</span>
		</div>
		<button
			type="button"
			onclick={() => (successMessage = null)}
			aria-label="Tutup"
			class="rounded p-0.5 text-emerald-700/70 hover:text-emerald-900 dark:text-emerald-300/70"
		>
			<X class="size-3.5" />
		</button>
	</div>
{/if}

<div class="mx-auto max-w-md space-y-3.5 pb-4">
	{#if errorMessage}
		<div
			role="alert"
			class="flex items-center gap-2 rounded-xl border border-destructive/30 bg-destructive/10 px-3 py-2.5 text-xs text-destructive"
		>
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	{#if loading}
		<div class="rounded-2xl border bg-card p-4">
			<div class="flex items-center gap-3.5">
				<Skeleton class="size-16 shrink-0 rounded-full" />
				<div class="flex-1 space-y-2">
					<Skeleton class="h-4 w-36" />
					<Skeleton class="h-3 w-48" />
					<Skeleton class="h-4 w-20 rounded-full" />
				</div>
			</div>
		</div>
		<div class="space-y-3 rounded-2xl border bg-card p-4">
			<Skeleton class="h-3 w-28" />
			<div class="grid grid-cols-2 gap-2.5">
				<Skeleton class="h-9 w-full" />
				<Skeleton class="h-9 w-full" />
			</div>
			<Skeleton class="h-9 w-full" />
			<Skeleton class="h-9 w-full" />
		</div>
	{:else}
		<!-- Kartu Identitas -->
		<section class="rounded-2xl border bg-card p-4">
			<div class="flex items-center gap-3.5">
				<div class="relative shrink-0">
					<button
						type="button"
						disabled={uploading}
						onclick={() => fileInput?.click()}
						aria-label="Ubah foto profil"
						class="group relative flex size-16 items-center justify-center overflow-hidden rounded-full border border-border bg-muted text-base font-bold text-primary focus-visible:ring-2 focus-visible:ring-primary focus-visible:outline-none"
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
						class="absolute -right-0.5 -bottom-0.5 flex size-6 items-center justify-center rounded-full border bg-card text-foreground shadow-xs transition-colors hover:bg-muted"
					>
						<Camera class="size-3" />
					</button>
				</div>

				<div class="min-w-0 flex-1">
					<h1 class="truncate text-base font-semibold tracking-tight text-foreground">
						{displayFullname}
					</h1>
					<p class="truncate text-xs text-muted-foreground">
						{email || profile?.login || '-'}
					</p>
					<div class="mt-1.5 flex flex-wrap items-center gap-1.5">
						<span
							class="inline-flex items-center rounded-md border bg-background px-2 py-0.5 text-[11px] font-medium text-foreground/80"
						>
							{roleText}
						</span>
						{#if department.trim()}
							<span class="truncate text-[11px] text-muted-foreground">
								• {department.trim()}
							</span>
						{/if}
						{#if auth.isAgent && (profile?.total_ratings ?? 0) > 0}
							<span
								class="inline-flex items-center gap-0.5 text-[11px] font-medium text-amber-700 dark:text-amber-300"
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
			</div>

			<div class="mt-3.5 flex items-center justify-between border-t pt-3">
				<span class="text-[11px] text-muted-foreground">
					{uploading ? 'Mengunggah foto...' : 'Ketuk foto untuk mengganti avatar'}
				</span>
				<button
					type="button"
					disabled={uploading}
					onclick={() => fileInput?.click()}
					class="text-xs font-medium text-primary hover:underline disabled:opacity-50"
				>
					{uploading ? 'Memproses...' : 'Pilih Foto'}
				</button>
			</div>

			{#if avatars.length > 1}
				<div class="mt-2.5 flex items-center gap-2 overflow-x-auto pt-1 pb-0.5">
					{#each avatars as av (av.id)}
						<div class="relative shrink-0">
							<button
								type="button"
								onclick={() => selectAvatar(av.id)}
								aria-label="Gunakan foto ini"
								class="size-9 overflow-hidden rounded-full border-2 transition-all {av.default
									? 'border-primary'
									: 'border-transparent opacity-70 hover:opacity-100'}"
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
									class="absolute -top-1 -right-1 flex size-4 items-center justify-center rounded-full border bg-card text-muted-foreground shadow-2xs hover:text-destructive"
								>
									<Trash2 class="size-2.5" />
								</button>
							{/if}
						</div>
					{/each}
				</div>
			{/if}
		</section>

		<!-- Form Data Diri & Keamanan -->
		<form onsubmit={handleSave} class="space-y-3.5">
			<section class="space-y-3 rounded-2xl border bg-card p-4">
				<h2 class="text-xs font-semibold tracking-wide text-muted-foreground uppercase">
					Data Diri
				</h2>

				<div class="grid grid-cols-2 gap-2.5">
					<div class="space-y-1">
						<Label for="mp-fn" class="text-xs">Nama Depan</Label>
						<Input id="mp-fn" bind:value={firstname} required disabled={saving} class="h-9 text-sm" />
					</div>
					<div class="space-y-1">
						<Label for="mp-ln" class="text-xs">Nama Belakang</Label>
						<Input id="mp-ln" bind:value={lastname} disabled={saving} class="h-9 text-sm" />
					</div>
				</div>

				<div class="space-y-1">
					<Label for="mp-em" class="text-xs">Alamat Email</Label>
					<Input
						id="mp-em"
						type="email"
						bind:value={email}
						required
						disabled={saving}
						class="h-9 text-sm"
					/>
				</div>

				<div class="grid grid-cols-2 gap-2.5">
					<div class="space-y-1">
						<Label for="mp-dept" class="text-xs">Unit / Departemen</Label>
						<Input
							id="mp-dept"
							bind:value={department}
							placeholder="Opsional"
							disabled={saving}
							class="h-9 text-sm"
						/>
					</div>
					<div class="space-y-1">
						<Label for="mp-ph" class="text-xs">No. Telepon</Label>
						<Input
							id="mp-ph"
							type="tel"
							bind:value={phone}
							placeholder="Opsional"
							disabled={saving}
							class="h-9 text-sm"
						/>
					</div>
				</div>
			</section>

			<!-- Bagian Kata Sandi (hanya dibuka saat dibutuhkan) -->
			<section class="overflow-hidden rounded-2xl border bg-card">
				<button
					type="button"
					onclick={() => (passwordOpen = !passwordOpen)}
					class="flex w-full items-center justify-between px-4 py-3 text-left transition-colors hover:bg-muted/30"
				>
					<div class="flex items-center gap-2.5">
						<KeyRound class="size-4 text-muted-foreground" />
						<div>
							<div class="text-xs font-semibold text-foreground">Ubah Kata Sandi</div>
							<div class="text-[11px] text-muted-foreground">
								{newPassword ? 'Kata sandi baru siap disimpan' : 'Ketuk jika ingin mengganti kata sandi'}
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
						class="border-t px-4 pt-3 pb-4"
					>
						<Label for="mp-pw" class="text-xs">Kata Sandi Baru</Label>
						<div class="relative mt-1">
							<Input
								id="mp-pw"
								type={showPassword ? 'text' : 'password'}
								autocomplete="new-password"
								bind:value={newPassword}
								placeholder="Masukkan kata sandi baru"
								disabled={saving}
								class="h-9 pr-9 text-sm"
							/>
							<button
								type="button"
								onclick={() => (showPassword = !showPassword)}
								aria-label={showPassword ? 'Sembunyikan kata sandi' : 'Lihat kata sandi'}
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
				{/if}
			</section>

			<!-- Tombol Aksi -->
			<div class="flex items-center gap-2 pt-0.5">
				{#if isDirty}
					<Button
						type="button"
						variant="outline"
						onclick={resetForm}
						disabled={saving}
						class="h-10 bg-card px-4 text-xs"
					>
						Batal
					</Button>
				{/if}
				<Button
					type="submit"
					disabled={saving || !isDirty}
					class="h-10 flex-1 text-xs font-semibold"
				>
					{saving ? 'Menyimpan...' : isDirty ? 'Simpan Perubahan' : 'Tidak Ada Perubahan'}
				</Button>
			</div>
		</form>
	{/if}
</div>
