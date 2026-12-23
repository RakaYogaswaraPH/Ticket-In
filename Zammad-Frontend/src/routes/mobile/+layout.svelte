<script lang="ts">
	import { onMount, onDestroy } from 'svelte';
	import { page } from '$app/state';
	import { goto } from '$app/navigation';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { notifications } from '#lib/stores/notifications.svelte.js';
	import { setDesktopModeForced } from '#lib/utils/mobile.js';
	import { theme } from '#lib/stores/theme.svelte.js';
	import BriskLogo from '#lib/components/brand/BriskLogo.svelte';
	import ThemeToggle from '#lib/components/layout/ThemeToggle.svelte';
	import { Ticket, PlusCircle, User, LogOut, Monitor } from '@lucide/svelte';
	import type { Snippet } from 'svelte';

	let { children }: { children: Snippet } = $props();

	const pathname = $derived(page.url.pathname);

	function switchToDesktop() {
		setDesktopModeForced(true);
		void goto('/');
	}

	async function handleLogout() {
		notifications.stopPolling();
		await auth.logout();
		await goto('/login', { replaceState: true });
		auth.completeSignOutTransition();
	}

	onMount(() => {
		notifications.startPolling();
	});

	onDestroy(() => {
		notifications.stopPolling();
	});
</script>

<div class="flex min-h-screen flex-col bg-background text-foreground">
	<!-- Minimalist Mobile Top Bar -->
	<header
		class="sticky top-0 z-30 flex h-13 items-center justify-between border-b bg-card/95 px-3.5 backdrop-blur-md"
	>
		<a href="/mobile" class="flex items-center gap-2">
			<BriskLogo size="sm" inverted={theme.isDark} />
		</a>

		<div class="flex items-center gap-1.5">
			<ThemeToggle compact />
			<span class="rounded-full bg-accent px-2 py-0.5 text-[10px] font-semibold text-accent-foreground">
				{auth.isAdmin ? 'Admin' : auth.isAgent ? 'Agent' : 'Customer'}
			</span>
			<button
				type="button"
				onclick={switchToDesktop}
				title="Buka Tampilan Desktop"
				class="inline-flex items-center gap-1 rounded-lg border px-2 py-1 text-[11px] font-medium text-muted-foreground transition-colors hover:bg-muted"
			>
				<Monitor class="size-3.5" />
				<span>Desktop</span>
			</button>
		</div>
	</header>

	<!-- Minimalist Content -->
	<main class="flex-1 px-3.5 pt-3 pb-20">
		{@render children()}
	</main>

	<!-- Fixed Bottom Navigation -->
	<nav
		aria-label="Navigasi Mobile"
		class="fixed inset-x-0 bottom-0 z-30 grid h-15 border-t bg-card/95 backdrop-blur-md {auth.isAgent
			? 'grid-cols-3'
			: 'grid-cols-4'}"
	>
		<a
			href="/mobile"
			class="flex flex-col items-center justify-center gap-0.5 text-[11px] font-medium transition-colors {pathname ===
				'/mobile' || pathname.startsWith('/mobile/tickets')
				? 'text-primary'
				: 'text-muted-foreground'}"
		>
			<Ticket class="size-4.5" />
			<span>Tiket</span>
		</a>
		{#if !auth.isAgent}
			<a
				href="/mobile/new"
				class="flex flex-col items-center justify-center gap-0.5 text-[11px] font-medium transition-colors {pathname ===
				'/mobile/new'
					? 'text-primary'
					: 'text-muted-foreground'}"
			>
				<PlusCircle class="size-4.5" />
				<span>Buat</span>
			</a>
		{/if}
		<a
			href="/mobile/profile"
			class="flex flex-col items-center justify-center gap-0.5 text-[11px] font-medium transition-colors {pathname ===
			'/mobile/profile'
				? 'text-primary'
				: 'text-muted-foreground'}"
		>
			<User class="size-4.5" />
			<span>Profil</span>
		</a>
		<button
			type="button"
			onclick={handleLogout}
			class="flex flex-col items-center justify-center gap-0.5 text-[11px] font-medium text-muted-foreground transition-colors hover:text-destructive"
		>
			<LogOut class="size-4.5" />
			<span>Keluar</span>
		</button>
	</nav>
</div>
