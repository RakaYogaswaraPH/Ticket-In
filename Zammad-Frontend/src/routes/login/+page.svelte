<script lang="ts">
	import { onMount } from 'svelte';
	import { goto } from '$app/navigation';
	import { fade, fly, slide } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { branding, getLogoIconSvg } from '#lib/stores/branding.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { isDesktopModeForced, isMobileDevice } from '#lib/utils/mobile.js';
	import { loginSchema } from '#lib/schemas/security.js';
	import BriskLogo from '#lib/components/brand/BriskLogo.svelte';
	import LoginBackdrop from '#lib/components/brand/LoginBackdrop.svelte';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { AlertCircle, ArrowRight, CheckCircle2, Eye, EyeOff, Loader2 } from '@lucide/svelte';

	let username = $state('');
	let password = $state('');
	let rememberMe = $state(false);
	let showPassword = $state(false);
	let validationError = $state<string | null>(null);
	let loginSuccess = $state(false);

	const cfg = $derived(branding.config);
	const isDark = $derived(cfg.login_theme === 'dark');
	const hasCustomLogo = $derived(cfg.logo_mode === 'image' && Boolean(cfg.logo_data_url));

	function formatLoginError(raw: string | null): string | null {
		if (!raw) return null;
		const msg = raw.trim();
		const lower = msg.toLowerCase();
		if (lower.includes('login failed') || lower.includes('double-checked your credentials') || lower.includes('invalid')) {
			return 'Email/username atau kata sandi salah. Silakan periksa kembali akun Anda.';
		}
		if (lower.includes('csrf')) {
			return 'Sesi halaman telah kedaluwarsa. Silakan muat ulang halaman lalu coba masuk kembali.';
		}
		if (lower.includes('already logged') || lower.includes('perangkat lain') || lower.includes('sesi aktif')) {
			return 'Akun ini sedang aktif di perangkat atau browser lain. Silakan keluar terlebih dahulu.';
		}
		if (lower.includes('too many') || lower.includes('rate limit') || lower.includes('try again later')) {
			return 'Terlalu banyak percobaan masuk yang gagal. Silakan tunggu beberapa saat lalu coba lagi.';
		}
		if (lower.includes('disabled') || lower.includes('inactive') || lower.includes('nonaktif')) {
			return 'Akun Anda sedang dinonaktifkan. Silakan hubungi administrator.';
		}
		if (lower.includes('verification') || lower.includes('not verified')) {
			return 'Akun Anda belum terverifikasi. Silakan periksa email verifikasi Anda.';
		}
		return msg;
	}

	const displayError = $derived(formatLoginError(validationError || auth.error));

	function tileHexPoints(cx: number, cy: number, r = 31): string {
		const pts: string[] = [];
		for (let i = 0; i < 6; i++) {
			const angle = ((60 * i - 30) * Math.PI) / 180;
			pts.push(`${(cx + r * Math.cos(angle)).toFixed(1)},${(cy + r * Math.sin(angle)).toFixed(1)}`);
		}
		return pts.join(' ');
	}

	onMount(() => {
		if (!branding.loaded) {
			void branding.refresh();
		}
	});

	async function handleSubmit(event: SubmitEvent) {
		event.preventDefault();
		validationError = null;
		const parsed = loginSchema.safeParse({ username, password, rememberMe });
		if (!parsed.success) {
			validationError = parsed.error.issues[0]?.message ?? 'Input login tidak valid.';
			return;
		}

		auth.signingInTransition = true;
		const ok = await auth.login(parsed.data.username, parsed.data.password, parsed.data.rememberMe);
		if (ok) {
			loginSuccess = true;
			await new Promise<void>((resolve) => setTimeout(resolve, 240));
			const dest = isMobileDevice() && !isDesktopModeForced() ? '/mobile' : '/';
			await goto(dest, { replaceState: true });
			auth.signingInTransition = false;
		} else {
			auth.signingInTransition = false;
			password = '';
		}
	}
</script>

<svelte:head>
	<title>{branding.pageTitle(i18n.t('login.signIn'))}</title>
</svelte:head>

<div
	class="relative min-h-dvh overflow-x-clip {isDark
		? 'bg-[#121215] text-[#FAF9F6]'
		: 'bg-background text-foreground'}"
	data-login-theme={cfg.login_theme}
>
	<!-- Unified Living Animated Login Backdrop (Single 60fps Instance) -->
	<LoginBackdrop pattern={cfg.login_pattern} theme={cfg.login_theme} />

	<!-- =======================================================================
	     MOBILE LAYOUT (< md)
	     ======================================================================= -->
	<div class="relative z-10 flex min-h-dvh flex-col justify-between px-5 py-7 md:hidden">
		<!-- Top Centered Brand Lockup -->
		<div
			class="flex flex-col items-center pt-4 text-center"
			in:fly={{ y: -8, duration: 300, easing: cubicOut }}
		>
			<div class="relative mb-3 flex size-14 items-center justify-center">
				<svg viewBox="0 0 64 64" class="size-full overflow-visible" aria-hidden="true">
					<polygon
						points={tileHexPoints(32, 32, 30)}
						fill="var(--primary)"
						fill-opacity="0.13"
						stroke="var(--primary)"
						stroke-opacity="0.45"
						stroke-width="1.2"
					/>
					<polygon
						points={tileHexPoints(32, 32, 23)}
						fill={isDark ? '#18181D' : '#FFFFFF'}
						stroke="var(--primary)"
						stroke-width="1.5"
					/>
					{#if !hasCustomLogo}
						<g transform="translate(20, 20)" style="color: var(--primary);">
							{@html getLogoIconSvg(cfg.logo_icon)}
						</g>
					{/if}
				</svg>
				{#if hasCustomLogo}
					<img
						src={cfg.logo_data_url}
						alt={cfg.app_name}
						class="pointer-events-none absolute size-6 object-contain"
					/>
				{/if}
			</div>
			<div class="text-lg font-bold tracking-tight {isDark ? 'text-[#FAF9F6]' : 'text-foreground'}">
				{cfg.app_name}
			</div>
			{#if cfg.app_subtitle}
				<div class="text-[11px] font-medium {isDark ? 'text-zinc-400' : 'text-muted-foreground'}">
					{cfg.app_subtitle}
				</div>
			{/if}
		</div>

		<!-- Middle Mobile Form Card -->
		<main class="my-auto py-5">
			<div
				class="relative mx-auto w-full max-w-sm"
				in:fly={{ y: 12, duration: 340, easing: cubicOut }}
			>
				<div
					class="pointer-events-none absolute inset-x-8 -top-px z-20 h-px bg-gradient-to-r from-transparent via-primary/80 to-transparent"
				></div>

				<div
					class="rounded-2xl border p-5 backdrop-blur-xl {isDark
						? 'border-white/[0.09] bg-[#18181D]/90 shadow-[0_20px_50px_-15px_rgba(0,0,0,0.8)]'
						: 'border-border bg-card/95 shadow-[0_20px_50px_-18px_rgba(24,24,27,0.14)]'}"
				>
					<div class="mb-4">
						<h1
							class="text-lg font-bold tracking-tight {isDark
								? 'text-[#FAF9F6]'
								: 'text-foreground'}"
						>
							{cfg.login_heading}
						</h1>
						{#if cfg.login_subheading}
							<p class="mt-0.5 text-xs {isDark ? 'text-zinc-400' : 'text-muted-foreground'}">
								{cfg.login_subheading}
							</p>
						{/if}
					</div>

					<form novalidate onsubmit={handleSubmit} class="space-y-3.5">
						{#if displayError}
							<div transition:slide={{ duration: 260, easing: cubicOut }} class="overflow-hidden">
								<div
									role="alert"
									in:fly={{ y: -6, duration: 260, easing: cubicOut }}
									out:fade={{ duration: 180 }}
									class="flex items-start gap-2 rounded-xl border border-red-500/30 bg-red-500/10 px-3 py-2.5 text-xs leading-relaxed {isDark
										? 'text-red-300'
										: 'text-red-700'}"
								>
									<AlertCircle class="mt-0.5 size-4 shrink-0 text-red-500" />
									<span>{displayError}</span>
								</div>
							</div>
						{/if}

						<div class="space-y-1.5">
							<Label
								for="m-username"
								class="text-xs font-medium {isDark ? 'text-zinc-300' : 'text-foreground'}"
							>
								{i18n.t('login.usernameLabel')}
							</Label>
							<input
								id="m-username"
								type="text"
								bind:value={username}
								placeholder="nama@instansi.id"
								autocomplete="username"
								disabled={auth.loading}
								class="flex h-11 w-full rounded-xl border px-3.5 py-2 text-sm focus:border-primary focus:ring-2 focus:ring-primary/20 focus:outline-none disabled:opacity-50 {isDark
									? 'login-input-dark border-white/10 bg-[#111114]/90 text-[#FAF9F6] placeholder:text-zinc-500'
									: 'border-input bg-background text-foreground placeholder:text-muted-foreground'}"
							/>
						</div>

						<div class="space-y-1.5">
							<Label
								for="m-password"
								class="text-xs font-medium {isDark ? 'text-zinc-300' : 'text-foreground'}"
							>
								{i18n.t('login.passwordLabel')}
							</Label>
							<div class="relative">
								<input
									id="m-password"
									type={showPassword ? 'text' : 'password'}
									bind:value={password}
									placeholder="••••••••"
									autocomplete="current-password"
									disabled={auth.loading}
									class="flex h-11 w-full rounded-xl border py-2 pr-11 pl-3.5 text-sm focus:border-primary focus:ring-2 focus:ring-primary/20 focus:outline-none disabled:opacity-50 {isDark
										? 'login-input-dark border-white/10 bg-[#111114]/90 text-[#FAF9F6] placeholder:text-zinc-500'
										: 'border-input bg-background text-foreground placeholder:text-muted-foreground'}"
								/>
								<button
									type="button"
									onclick={() => (showPassword = !showPassword)}
									aria-label={showPassword ? 'Sembunyikan sandi' : 'Lihat sandi'}
									class="absolute inset-y-0 right-0 flex items-center px-3.5 transition-colors {isDark
										? 'text-zinc-500 hover:text-zinc-200'
										: 'text-muted-foreground hover:text-foreground'}"
								>
									{#if showPassword}
										<EyeOff class="size-4" />
									{:else}
										<Eye class="size-4" />
									{/if}
								</button>
							</div>
						</div>

						<div class="pt-0.5">
							<label
								class="inline-flex cursor-pointer items-center gap-2 text-xs select-none {isDark
									? 'text-zinc-400'
									: 'text-muted-foreground'}"
							>
								<input
									type="checkbox"
									bind:checked={rememberMe}
									disabled={auth.loading}
									class="size-4 rounded border-input accent-primary"
								/>
								<span>{i18n.t('login.rememberMe')}</span>
							</label>
						</div>

						<Button
							type="submit"
							disabled={auth.loading || loginSuccess}
							class="group mt-1 h-11 w-full rounded-xl bg-primary text-sm font-semibold text-primary-foreground shadow-md shadow-primary/20 transition-all duration-300 hover:bg-brand-hover"
						>
							{#if loginSuccess}
								<CheckCircle2 class="mr-2 size-4" />
								<span>{i18n.t('login.success')}</span>
							{:else if auth.loading}
								<Loader2 class="mr-2 size-4 animate-spin" />
								<span>{i18n.t('login.verifying')}</span>
							{:else}
								<span>{i18n.t('login.signIn')}</span>
								<ArrowRight
									class="ml-2 size-4 transition-transform duration-200 group-hover:translate-x-0.5"
								/>
							{/if}
						</Button>
					</form>
				</div>
			</div>
		</main>

		<footer class="text-[11px] {isDark ? 'text-zinc-500' : 'text-muted-foreground'}">
			{branding.footerDisplay}
		</footer>
	</div>

	<!-- =======================================================================
	     DESKTOP & TABLET LAYOUT (md+)
	     ======================================================================= -->
	<div class="relative z-10 hidden min-h-screen flex-col justify-between md:flex">
		<!-- Top Brand Anchor -->
		<header class="flex items-center justify-between px-10 pt-8">
			<BriskLogo size="md" inverted={isDark} />
		</header>

		<!-- Centered Harmonized Login Card -->
		<main class="flex flex-1 items-center justify-center px-6 py-8">
			<div
				class="relative w-full max-w-[415px]"
				in:fly={{ y: 14, duration: 360, easing: cubicOut }}
			>
				<div
					class="pointer-events-none absolute inset-x-10 -top-px z-20 h-px bg-gradient-to-r from-transparent via-primary/80 to-transparent"
				></div>

				<div
					class="rounded-2xl border p-7 backdrop-blur-xl sm:p-8 {isDark
						? 'border-white/[0.09] bg-[#18181D]/90 shadow-[0_24px_64px_-16px_rgba(0,0,0,0.75)]'
						: 'border-border bg-card/95 shadow-[0_24px_64px_-18px_rgba(24,24,27,0.14)]'}"
				>
					<div class="mb-6 flex items-center gap-3.5">
						<div class="relative flex size-11 shrink-0 items-center justify-center">
							<svg viewBox="0 0 56 56" class="size-full overflow-visible" aria-hidden="true">
								<polygon
									points={tileHexPoints(28, 28, 26)}
									fill="var(--primary)"
									fill-opacity="0.12"
									stroke="var(--primary)"
									stroke-opacity="0.45"
									stroke-width="1.2"
								/>
								<polygon
									points={tileHexPoints(28, 28, 20)}
									fill={isDark ? '#121215' : '#FFFFFF'}
									stroke="var(--primary)"
									stroke-width="1.4"
								/>
								{#if !hasCustomLogo}
									<g transform="translate(17.5, 17.5) scale(0.88)" style="color: var(--primary);">
										{@html getLogoIconSvg(cfg.logo_icon)}
									</g>
								{/if}
							</svg>
							{#if hasCustomLogo}
								<img
									src={cfg.logo_data_url}
									alt={cfg.app_name}
									class="pointer-events-none absolute size-5 object-contain"
								/>
							{/if}
						</div>
						<div class="min-w-0">
							<h1
								class="truncate text-xl font-bold tracking-tight {isDark
									? 'text-[#FAF9F6]'
									: 'text-foreground'}"
							>
								{cfg.login_heading}
							</h1>
							{#if cfg.login_subheading}
								<p class="mt-0.5 text-xs {isDark ? 'text-zinc-400' : 'text-muted-foreground'}">
									{cfg.login_subheading}
								</p>
							{/if}
						</div>
					</div>

					<form novalidate onsubmit={handleSubmit} class="space-y-4">
						{#if displayError}
							<div transition:slide={{ duration: 260, easing: cubicOut }} class="overflow-hidden">
								<div
									role="alert"
									in:fly={{ y: -6, duration: 260, easing: cubicOut }}
									out:fade={{ duration: 180 }}
									class="flex items-start gap-2 rounded-xl border border-red-500/30 bg-red-500/10 p-3 text-xs leading-relaxed {isDark
										? 'text-red-300'
										: 'text-red-700'}"
								>
									<AlertCircle class="mt-0.5 size-4 shrink-0 text-red-500" />
									<span>{displayError}</span>
								</div>
							</div>
						{/if}

						<div class="space-y-1.5">
							<Label
								for="d-username"
								class="text-xs font-medium {isDark ? 'text-zinc-300' : 'text-foreground'}"
							>
								{i18n.t('login.usernameLabel')}
							</Label>
							<input
								id="d-username"
								type="text"
								bind:value={username}
								placeholder="nama@instansi.id"
								autocomplete="username"
								disabled={auth.loading}
								class="flex h-11 w-full rounded-xl border px-3.5 py-2 text-sm focus:border-primary focus:ring-2 focus:ring-primary/20 focus:outline-none disabled:opacity-50 {isDark
									? 'login-input-dark border-white/10 bg-[#111114]/90 text-[#FAF9F6] placeholder:text-zinc-500'
									: 'border-input bg-background text-foreground placeholder:text-muted-foreground'}"
							/>
						</div>

						<div class="space-y-1.5">
							<Label
								for="d-password"
								class="text-xs font-medium {isDark ? 'text-zinc-300' : 'text-foreground'}"
							>
								{i18n.t('login.passwordLabel')}
							</Label>
							<div class="relative">
								<input
									id="d-password"
									type={showPassword ? 'text' : 'password'}
									bind:value={password}
									placeholder="••••••••"
									autocomplete="current-password"
									disabled={auth.loading}
									class="flex h-11 w-full rounded-xl border py-2 pr-11 pl-3.5 text-sm focus:border-primary focus:ring-2 focus:ring-primary/20 focus:outline-none disabled:opacity-50 {isDark
										? 'login-input-dark border-white/10 bg-[#111114]/90 text-[#FAF9F6] placeholder:text-zinc-500'
										: 'border-input bg-background text-foreground placeholder:text-muted-foreground'}"
								/>
								<button
									type="button"
									onclick={() => (showPassword = !showPassword)}
									aria-label={showPassword ? 'Sembunyikan sandi' : 'Lihat sandi'}
									class="absolute inset-y-0 right-0 flex min-w-11 items-center justify-center px-3 transition-colors {isDark
										? 'text-zinc-500 hover:text-zinc-200'
										: 'text-muted-foreground hover:text-foreground'}"
								>
									{#if showPassword}
										<EyeOff class="size-4" />
									{:else}
										<Eye class="size-4" />
									{/if}
								</button>
							</div>
						</div>

						<div class="pt-0.5">
							<label
								class="inline-flex cursor-pointer items-center gap-2 text-xs select-none {isDark
									? 'text-zinc-400 hover:text-zinc-300'
									: 'text-muted-foreground hover:text-foreground'}"
							>
								<input
									type="checkbox"
									bind:checked={rememberMe}
									disabled={auth.loading}
									class="size-3.5 rounded border-input accent-primary"
								/>
								<span>{i18n.t('login.rememberMe')}</span>
							</label>
						</div>

						<Button
							type="submit"
							disabled={auth.loading || loginSuccess}
							class="group mt-1 h-11 w-full rounded-xl bg-primary font-semibold text-primary-foreground shadow-md shadow-primary/20 transition-all duration-300 hover:bg-brand-hover"
						>
							{#if loginSuccess}
								<CheckCircle2 class="mr-2 size-4" />
								<span>{i18n.t('login.success')}</span>
							{:else if auth.loading}
								<Loader2 class="mr-2 size-4 animate-spin" />
								<span>{i18n.t('login.verifying')}</span>
							{:else}
								<span>{i18n.t('login.signIn')}</span>
								<ArrowRight
									class="ml-2 size-4 transition-transform duration-200 group-hover:translate-x-0.5"
								/>
							{/if}
						</Button>
					</form>
				</div>
			</div>
		</main>

		<footer class="px-10 pb-6 text-xs {isDark ? 'text-zinc-500' : 'text-muted-foreground'}">
			{branding.footerDisplay}
		</footer>
	</div>
</div>

<style>
	.login-input-dark:-webkit-autofill,
	.login-input-dark:-webkit-autofill:hover,
	.login-input-dark:-webkit-autofill:focus,
	.login-input-dark:autofill {
		-webkit-box-shadow: 0 0 0 1000px #111114 inset !important;
		box-shadow: 0 0 0 1000px #111114 inset !important;
		-webkit-text-fill-color: #faf9f6 !important;
		color: #faf9f6 !important;
		caret-color: #faf9f6;
	}

</style>
