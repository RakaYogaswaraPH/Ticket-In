<script lang="ts">
	import { onMount, onDestroy } from 'svelte';
	import { page } from '$app/state';
	import { goto } from '$app/navigation';
	import type { TransitionConfig } from 'svelte/transition';
	import { cubicOut, cubicInOut } from 'svelte/easing';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { notifications } from '#lib/stores/notifications.svelte.js';
	import { setDesktopModeForced } from '#lib/utils/mobile.js';
	import { theme } from '#lib/stores/theme.svelte.js';
	import BriskLogo from '#lib/components/brand/BriskLogo.svelte';
	import ThemeToggle from '#lib/components/layout/ThemeToggle.svelte';
	import NotificationToaster from '#lib/components/layout/NotificationToaster.svelte';
	import SuccessToastHost from '#lib/components/layout/SuccessToastHost.svelte';
	import AiChatWidget from '#lib/components/ai/AiChatWidget.svelte';
	import { Ticket, Plus, User, LogOut, Monitor } from '@lucide/svelte';
	import type { Snippet } from 'svelte';

	let { children }: { children: Snippet } = $props();

	const pathname = $derived(page.url.pathname);

	function routeRank(path: string): number {
		if (path.startsWith('/mobile/tickets/')) return 10;
		if (path === '/mobile/new') return 1;
		if (path === '/mobile/profile') return 2;
		return 0;
	}

	let prevPath = $state(page.url.pathname);
	let navDirection = $state<1 | -1>(1);

	$effect(() => {
		const nextPath = page.url.pathname;
		if (nextPath !== prevPath) {
			navDirection = routeRank(nextPath) >= routeRank(prevPath) ? 1 : -1;
			prevPath = nextPath;
		}
	});

	function pageEnter(_node: Element): TransitionConfig {
		const offset = navDirection * 22;
		return {
			duration: 300,
			delay: 25,
			easing: cubicOut,
			css: (t, u) =>
				`opacity: ${Math.min(1, t * 1.15)}; transform: translate3d(${(u * offset).toFixed(2)}px, 0, 0);`
		};
	}

	function pageExit(_node: Element): TransitionConfig {
		const offset = -navDirection * 18;
		return {
			duration: 210,
			easing: cubicInOut,
			css: (t, u) =>
				`opacity: ${t}; transform: translate3d(${(u * offset).toFixed(2)}px, 0, 0); pointer-events: none;`
		};
	}

	const isTicketsTab = $derived(pathname === '/mobile' || pathname.startsWith('/mobile/tickets'));
	const isNewTab = $derived(pathname === '/mobile/new');
	const isProfileTab = $derived(pathname === '/mobile/profile');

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

<div class="relative flex min-h-dvh flex-col bg-muted/35 text-foreground dark:bg-background">
	<!-- Compact, Calm Mobile Top Bar -->
	<header
		class="sticky top-0 z-30 flex h-14 items-center justify-between border-b border-border/60 bg-background/85 px-4 backdrop-blur-xl"
	>
		<a
			href="/mobile"
			class="flex min-h-11 items-center transition-opacity active:opacity-70"
		>
			<BriskLogo size="sm" inverted={theme.isDark} />
		</a>

		<div class="flex items-center gap-0.5">
			<ThemeToggle compact />
			<button
				type="button"
				onclick={switchToDesktop}
				title="Buka Tampilan Desktop"
				aria-label="Buka Tampilan Desktop"
				class="flex min-h-11 min-w-11 items-center justify-center rounded-full text-muted-foreground transition-colors hover:bg-muted hover:text-foreground active:scale-95"
			>
				<Monitor class="size-[18px]" />
			</button>
		</div>
	</header>

	<!-- Persistent Shell Content with Smooth Overlapping Directional Transitions -->
	<main class="grid flex-1 overflow-x-clip px-4 pt-4 pb-[calc(6.25rem+env(safe-area-inset-bottom))] [&>*]:col-start-1 [&>*]:row-start-1">
		{#key pathname}
			<div
				in:pageEnter
				out:pageExit
				class="min-w-0 w-full will-change-[transform,opacity]"
			>
				{@render children()}
			</div>
		{/key}
	</main>

	<!-- Floating Capsule Bottom Dock (Native Feel, >= 44px Tap Targets) -->
	<div class="pointer-events-none fixed inset-x-0 bottom-[calc(0.75rem+env(safe-area-inset-bottom))] z-30 flex justify-center px-4">
		<nav
			aria-label="Navigasi Mobile"
			class="pointer-events-auto grid w-full max-w-sm items-center gap-1 rounded-full border border-border/80 bg-card/90 p-1.5 shadow-[0_12px_36px_-10px_rgba(0,0,0,0.22)] ring-1 ring-black/[0.03] backdrop-blur-xl dark:bg-card/85 dark:ring-white/[0.06] {auth.isAgent
				? 'grid-cols-3'
				: 'grid-cols-4'}"
		>
			<a
				href="/mobile"
				class="group relative flex min-h-11 flex-col items-center justify-center gap-0.5 rounded-full px-2 py-1 text-[10px] font-semibold tracking-tight transition-all duration-200 active:scale-95 {isTicketsTab
					? 'bg-primary/12 text-primary'
					: 'text-muted-foreground hover:text-foreground'}"
			>
				<Ticket class="size-[18px] transition-transform duration-200 {isTicketsTab ? 'scale-105' : ''}" strokeWidth={isTicketsTab ? 2.3 : 1.9} />
				<span>{i18n.t('nav.tickets')}</span>
			</a>

			{#if !auth.isAgent}
				<a
					href="/mobile/new"
					class="group relative flex min-h-11 flex-col items-center justify-center gap-0.5 rounded-full px-2 py-1 text-[10px] font-semibold tracking-tight transition-all duration-200 active:scale-95 {isNewTab
						? 'bg-primary/12 text-primary'
						: 'text-muted-foreground hover:text-foreground'}"
				>
					<span
						class="flex size-5 items-center justify-center rounded-full transition-transform duration-200 {isNewTab
							? 'bg-primary text-primary-foreground scale-105'
							: 'bg-muted text-foreground/80'}"
					>
						<Plus class="size-3.5" strokeWidth={2.5} />
					</span>
					<span>{i18n.t('nav.newTicket')}</span>
				</a>
			{/if}

			<a
				href="/mobile/profile"
				class="group relative flex min-h-11 flex-col items-center justify-center gap-0.5 rounded-full px-2 py-1 text-[10px] font-semibold tracking-tight transition-all duration-200 active:scale-95 {isProfileTab
					? 'bg-primary/12 text-primary'
					: 'text-muted-foreground hover:text-foreground'}"
			>
				<User class="size-[18px] transition-transform duration-200 {isProfileTab ? 'scale-105' : ''}" strokeWidth={isProfileTab ? 2.3 : 1.9} />
				<span>{i18n.t('nav.profile')}</span>
			</a>

			<button
				type="button"
				onclick={handleLogout}
				class="flex min-h-11 flex-col items-center justify-center gap-0.5 rounded-full px-2 py-1 text-[10px] font-semibold tracking-tight text-muted-foreground transition-all duration-200 hover:bg-destructive/10 hover:text-destructive active:scale-95"
			>
				<LogOut class="size-[18px]" strokeWidth={1.9} />
				<span>{i18n.t('nav.logout')}</span>
			</button>
		</nav>
	</div>
</div>

<NotificationToaster />
<SuccessToastHost />
<AiChatWidget />
