<script lang="ts">
	import './layout.css';
	import { onMount } from 'svelte';
	import { fade, fly, type TransitionConfig } from 'svelte/transition';
	import { cubicInOut, cubicOut } from 'svelte/easing';
	import { page } from '$app/state';
	import { goto } from '$app/navigation';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { branding } from '#lib/stores/branding.svelte.js';
	import { theme } from '#lib/stores/theme.svelte.js';
	import {
		isDesktopModeForced,
		isMobileDevice,
		subscribeMobileChange
	} from '#lib/utils/mobile.js';
	import AppShell from '#lib/components/layout/AppShell.svelte';
	import PoweredByZammad from '#lib/components/brand/PoweredByZammad.svelte';
	import BriskPreloader from '#lib/components/brand/BriskPreloader.svelte';
	import type { LayoutProps } from './$types';

	let { children }: LayoutProps = $props();
	let preloaderDone = $state(false);
	let isMobileView = $state(false);

	const isLoginRoute = $derived(page.url.pathname === '/login');
	const isMobileRoute = $derived(page.url.pathname.startsWith('/mobile'));
	const routeTransitionKey = $derived(
		page.url.pathname.startsWith('/settings') ? '/settings' : page.url.pathname
	);

	// Distinct top-level stage key so Login <-> Portal transitions cross-dissolve smoothly
	const shellStage = $derived.by<'login' | 'mobile' | 'desktop'>(() => {
		if (isLoginRoute) return 'login';
		if (isMobileRoute && (auth.isAuthenticated || auth.signingOutTransition)) return 'mobile';
		if (auth.isAuthenticated || auth.signingOutTransition) return 'desktop';
		return 'login';
	});

	function preloaderDissolve(
		_node: Element,
		{ duration = 560 }: { duration?: number } = {}
	): TransitionConfig {
		return {
			duration,
			easing: cubicInOut,
			css: (t) => {
				const scale = 1 + (1 - t) * 0.035;
				return `opacity: ${t}; transform: scale(${scale.toFixed(4)}); pointer-events: none;`;
			}
		};
	}

	function stageEnter(
		_node: Element,
		{ duration = 480, delay = 70 }: { duration?: number; delay?: number } = {}
	): TransitionConfig {
		return {
			duration,
			delay,
			easing: cubicOut,
			css: (t, u) =>
				`opacity: ${t}; transform: translate3d(0, ${(u * 14).toFixed(2)}px, 0) scale(${(1 - u * 0.015).toFixed(4)});`
		};
	}

	function stageExit(
		_node: Element,
		{ duration = 360 }: { duration?: number } = {}
	): TransitionConfig {
		return {
			duration,
			easing: cubicInOut,
			css: (t, u) =>
				`opacity: ${t}; transform: translate3d(0, ${(-u * 8).toFixed(2)}px, 0) scale(${(1 - u * 0.016).toFixed(4)}); pointer-events: none;`
		};
	}

	onMount(() => {
		const stopMobileWatch = subscribeMobileChange((mobile) => {
			isMobileView = mobile;
		});

		const durMap = { fast: 1000, normal: 2000, dramatic: 3200 } as const;
		const delayMs = branding.config.show_preloader
			? (durMap[branding.config.preloader_duration] ?? 2000)
			: 0;
		const minDelay =
			delayMs > 0 ? new Promise<void>((resolve) => setTimeout(resolve, delayMs)) : Promise.resolve();
		void Promise.all([auth.checkSession(), minDelay]).finally(() => {
			preloaderDone = true;
		});

		const handlePageShow = (event: PageTransitionEvent) => {
			if (event.persisted) {
				void auth.checkSession();
			}
		};
		window.addEventListener('pageshow', handlePageShow);
		return () => {
			stopMobileWatch();
			window.removeEventListener('pageshow', handlePageShow);
		};
	});

	$effect(() => {
		if (!auth.initialized || auth.signingInTransition || auth.signingOutTransition) {
			return;
		}

		const shouldUseMobile = isMobileView && !isDesktopModeForced();

		if (!auth.isAuthenticated && !isLoginRoute) {
			void goto('/login', { replaceState: true });
		} else if (auth.isAuthenticated && isLoginRoute) {
			void goto(shouldUseMobile ? '/mobile' : '/', { replaceState: true });
		} else if (auth.isAuthenticated && !isMobileRoute && shouldUseMobile) {
			const ticketMatch = page.url.pathname.match(/^\/tickets\/(\d+)$/);
			if (ticketMatch) {
				void goto(`/mobile/tickets/${ticketMatch[1]}`);
			} else if (page.url.pathname === '/tickets/new') {
				void goto('/mobile/new');
			} else if (page.url.pathname === '/profile') {
				void goto('/mobile/profile');
			} else {
				void goto('/mobile');
			}
		} else if (auth.isAuthenticated && isMobileRoute && !isMobileView && !isMobileDevice()) {
			const mobileTicketMatch = page.url.pathname.match(/^\/mobile\/tickets\/(\d+)$/);
			if (mobileTicketMatch) {
				void goto(`/tickets/${mobileTicketMatch[1]}`);
			} else if (page.url.pathname === '/mobile/new') {
				void goto('/tickets/new');
			} else if (page.url.pathname === '/mobile/profile') {
				void goto('/profile');
			} else {
				void goto('/');
			}
		}
	});
</script>

<svelte:head>
	<link rel="icon" href={branding.faviconHref} />
</svelte:head>

<!-- Full-Viewport Preloader Overlay: Enters smoothly & dissolves over the ready destination stage -->
{#if (!auth.initialized || !preloaderDone) && branding.config.show_preloader}
	<div
		class="fixed inset-0 z-[100] overflow-hidden"
		in:fade={{ duration: 240, easing: cubicOut }}
		out:preloaderDissolve={{ duration: 560 }}
	>
		<BriskPreloader />
	</div>
{/if}

<!-- Overlapping Grid Stage Container (NO overflow-hidden here so position:sticky works globally!) -->
{#if auth.initialized}
	<div class="grid min-h-dvh w-full [&>*]:col-start-1 [&>*]:row-start-1">
		{#key shellStage}
			<div
				class="min-w-0 transition-opacity duration-200 {auth.signingOutTransition &&
				shellStage !== 'login'
					? 'pointer-events-none opacity-75'
					: ''}"
				in:stageEnter={{ duration: 480, delay: 75 }}
				out:stageExit={{ duration: 360 }}
			>
				{#if shellStage === 'login'}
					{#if isLoginRoute}
						{@render children()}
					{/if}
				{:else if shellStage === 'mobile'}
					{@render children()}
				{:else}
					<AppShell>
						{#key routeTransitionKey}
							<div in:fly={{ y: 8, duration: 220, easing: cubicOut }}>
								{@render children()}
							</div>
						{/key}
					</AppShell>
				{/if}
			</div>
		{/key}
	</div>
{/if}

{#if !isMobileRoute && preloaderDone && branding.config.show_powered_by}
	<div transition:fade={{ duration: 340, easing: cubicOut }}>
		<PoweredByZammad
			dark={isLoginRoute ? branding.config.login_theme === 'dark' : theme.isDark}
		/>
	</div>
{/if}
