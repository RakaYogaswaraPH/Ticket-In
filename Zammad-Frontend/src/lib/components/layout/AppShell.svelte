<script lang="ts">
	import { onMount, onDestroy } from 'svelte';
	import { api } from '#lib/api/client.js';
	import { page } from '$app/state';
	import { goto } from '$app/navigation';
	import { fly } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import type { Snippet } from 'svelte';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { branding } from '#lib/stores/branding.svelte.js';
	import { i18n, type TranslationKey } from '#lib/stores/i18n.svelte.js';
	import { theme } from '#lib/stores/theme.svelte.js';
	import { notifications } from '#lib/stores/notifications.svelte.js';
	import { isDesktopModeForced, setDesktopModeForced } from '#lib/utils/mobile.js';
	import BriskLogo from '#lib/components/brand/BriskLogo.svelte';
	import NotificationToaster from '#lib/components/layout/NotificationToaster.svelte';
	import SuccessToastHost from '#lib/components/layout/SuccessToastHost.svelte';
	import ThemeToggle from '#lib/components/layout/ThemeToggle.svelte';
	import AiChatWidget from '#lib/components/ai/AiChatWidget.svelte';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import { Separator } from '#lib/components/ui/separator/index.js';
	import {
		LayoutDashboard,
		Ticket,
		Clock,
		Star,
		Activity,
		Users,
		Settings,
		User,
		LogOut,
		Menu,
		X,
		ChevronUp,
		ChevronsLeft,
		Smartphone,
		Volume2,
		VolumeX
	} from '@lucide/svelte';

	interface Props {
		children: Snippet;
	}

	const SIDEBAR_STORAGE_KEY = 'brisk_sidebar_collapsed';
	const isDarkSidebar = $derived(branding.config.sidebar_style === 'dark' || theme.isDark);

	let { children }: Props = $props();
	let mobileMenuOpen = $state(false);
	let profileMenuOpen = $state(false);
	let desktopForced = $state(isDesktopModeForced());
	let sidebarCollapsed = $state(
		typeof localStorage !== 'undefined' && localStorage.getItem(SIDEBAR_STORAGE_KEY) === 'true'
	);

	function switchToMobile() {
		setDesktopModeForced(false);
		desktopForced = false;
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
	}

	function toggleSidebarCollapse() {
		sidebarCollapsed = !sidebarCollapsed;
		if (typeof localStorage !== 'undefined') {
			localStorage.setItem(SIDEBAR_STORAGE_KEY, String(sidebarCollapsed));
		}
	}

	interface NavItem {
		labelKey: TranslationKey;
		href: string;
		icon: typeof LayoutDashboard;
		roles?: Array<'admin' | 'agent' | 'customer'>;
	}

	const navItems: NavItem[] = [
		{ labelKey: 'nav.dashboard', href: '/', icon: LayoutDashboard },
		{ labelKey: 'nav.tickets', href: '/tickets', icon: Ticket },
		{ labelKey: 'nav.slaReports', href: '/sla-reports', icon: Clock, roles: ['admin', 'agent'] },
		{ labelKey: 'nav.ratings', href: '/ratings', icon: Star },
		{ labelKey: 'nav.users', href: '/users', icon: Users, roles: ['admin', 'agent'] },
		{ labelKey: 'nav.activityLogs', href: '/activity-logs', icon: Activity, roles: ['admin', 'agent'] }
	];

	const visibleNavItems = $derived(
		navItems.filter((item) => {
			if (item.href === '/users') return auth.canViewUsersOverview;
			if (!item.roles) return true;
			return auth.roles.some((r) => item.roles?.includes(r));
		})
	);

	const roleLabel = $derived.by(() => {
		if (auth.primaryRole === 'admin') return i18n.t('role.admin');
		if (auth.primaryRole === 'agent') return i18n.t('role.agent');
		if (auth.primaryRole === 'customer') return i18n.t('role.customer');
		return i18n.t('role.user');
	});

	const userInitials = $derived.by(() => {
		const name = auth.displayName || 'U';
		return name
			.split(' ')
			.map((p) => p[0])
			.filter(Boolean)
			.slice(0, 2)
			.join('')
			.toUpperCase();
	});

	async function handleLogout() {
		profileMenuOpen = false;
		notifications.stopPolling();
		await auth.logout();
		await goto('/login', { replaceState: true });
		auth.completeSignOutTransition();
	}

	function isActive(href: string): boolean {
		if (href === '/') return page.url.pathname === '/';
		return page.url.pathname.startsWith(href);
	}

	onMount(() => {
		notifications.startPolling();
		const pingPresence = () => {
			if (!auth.isAuthenticated) return;
			if (typeof document !== 'undefined' && document.visibilityState === 'hidden') return;
			void api
				.post<{ can_view_users_overview?: boolean }>('/api/v1/presence/ping', {})
				.then((res) => {
					if (typeof res?.can_view_users_overview === 'boolean') {
						auth.usersOverviewPerm = res.can_view_users_overview;
					}
				})
				.catch(() => {});
		};
		pingPresence();
		const presenceInterval = window.setInterval(pingPresence, 30_000);
		const handleVis = () => {
			if (document.visibilityState === 'visible') pingPresence();
		};
		document.addEventListener('visibilitychange', handleVis);

		return () => {
			window.clearInterval(presenceInterval);
			document.removeEventListener('visibilitychange', handleVis);
		};
	});

	onDestroy(() => {
		notifications.stopPolling();
	});
</script>

<div class="flex min-h-dvh bg-muted/30">
	<!-- Mobile Backdrop -->
	{#if mobileMenuOpen}
		<button
			type="button"
			aria-label="Tutup menu"
			class="fixed inset-0 z-30 bg-black/40 lg:hidden"
			onclick={() => (mobileMenuOpen = false)}
		></button>
	{/if}

	<!-- Stagnant / Sticky Smooth Collapsible Sidebar -->
	<aside
		class="fixed inset-y-0 left-0 z-40 flex h-dvh shrink-0 flex-col border-r border-sidebar-border bg-sidebar text-sidebar-foreground transition-[width,transform,background-color] duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] lg:sticky lg:top-0 lg:self-start lg:translate-x-0 {sidebarCollapsed
			? 'w-64 lg:w-[68px]'
			: 'w-64'} {mobileMenuOpen ? 'translate-x-0' : '-translate-x-full'}"
	>
		<!-- Logo + Smooth Collapse Toggle -->
		<div class="flex h-16 shrink-0 items-center justify-between overflow-hidden border-b border-sidebar-border px-3.5">
			<a
				href="/"
				class="group flex items-center overflow-hidden whitespace-nowrap transition-[max-width,opacity] duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] {sidebarCollapsed
					? 'lg:max-w-0 lg:opacity-0'
					: 'max-w-[180px] opacity-100'}"
			>
				<BriskLogo size="sm" inverted={isDarkSidebar} />
			</a>

			<button
				type="button"
				onclick={toggleSidebarCollapse}
				title={sidebarCollapsed ? 'Buka Sidebar' : 'Tutup Sidebar'}
				aria-label={sidebarCollapsed ? 'Buka Sidebar' : 'Tutup Sidebar'}
				class="hidden size-9 shrink-0 items-center justify-center rounded-lg text-sidebar-foreground/70 transition-colors hover:bg-sidebar-accent hover:text-sidebar-accent-foreground lg:flex"
			>
				<ChevronsLeft
					class="size-4 transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] {sidebarCollapsed
						? 'rotate-180'
						: ''}"
				/>
			</button>

			<Button
				variant="ghost"
				size="icon"
				class="min-h-11 min-w-11 lg:hidden"
				onclick={() => (mobileMenuOpen = false)}
				aria-label="Tutup sidebar"
			>
				<X class="size-4" />
			</Button>
		</div>

		<!-- Navigation (fixed icon slot so icons never jump) -->
		<nav class="flex-1 space-y-1.5 overflow-x-hidden overflow-y-auto p-3">
			{#each visibleNavItems as item (item.href)}
				{@const Icon = item.icon}
				{@const navLabel = i18n.t(item.labelKey)}
				<a
					href={item.href}
					title={sidebarCollapsed ? navLabel : undefined}
					onclick={() => (mobileMenuOpen = false)}
					class="flex items-center rounded-lg px-2.5 py-2 text-sm font-medium whitespace-nowrap transition-colors duration-200 {isActive(
						item.href
					)
						? 'bg-primary text-primary-foreground shadow-xs'
						: 'text-sidebar-foreground/75 hover:bg-sidebar-accent hover:text-sidebar-accent-foreground'}"
				>
					<span class="flex size-6 shrink-0 items-center justify-center">
						<Icon class="size-4" />
					</span>
					<span
						class="overflow-hidden transition-[max-width,opacity,margin] duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] {sidebarCollapsed
							? 'lg:ml-0 lg:max-w-0 lg:opacity-0'
							: 'ml-2.5 max-w-[160px] opacity-100'}"
					>
						{navLabel}
					</span>
				</a>
			{/each}
		</nav>

		<!-- User Profile + Direct Settings Drop-Up -->
		<div class="relative shrink-0 border-t border-sidebar-border bg-sidebar p-2.5">
			{#if profileMenuOpen}
				<button
					type="button"
					aria-label="Tutup menu profil"
					class="fixed inset-0 z-40 cursor-default"
					onclick={() => (profileMenuOpen = false)}
				></button>

				<div
					transition:fly={{ y: 10, duration: 200, easing: cubicOut }}
					class="absolute bottom-full left-2.5 z-50 mb-2 overflow-hidden rounded-xl border bg-card text-card-foreground shadow-xl shadow-black/10 {sidebarCollapsed
						? 'w-52'
						: 'right-2.5'}"
				>
					<div class="p-1.5">
						<a
							href="/profile"
							onclick={() => {
								profileMenuOpen = false;
								mobileMenuOpen = false;
							}}
							class="flex w-full items-center gap-2.5 rounded-lg px-2.5 py-2 text-sm font-medium text-foreground transition-colors hover:bg-accent hover:text-accent-foreground"
						>
							<User class="size-4 text-primary" />
							<span>{i18n.t('nav.profile')}</span>
						</a>

						{#if auth.isAdmin}
							<a
								href="/settings/users"
								onclick={() => {
									profileMenuOpen = false;
									mobileMenuOpen = false;
								}}
								class="flex w-full items-center gap-2.5 rounded-lg px-2.5 py-2 text-sm font-medium text-foreground transition-colors hover:bg-accent hover:text-accent-foreground"
							>
								<Settings class="size-4 text-primary" />
								<span>{i18n.t('nav.settings')}</span>
							</a>
						{/if}

						<Separator class="my-1.5" />

						<button
							type="button"
							onclick={handleLogout}
							class="flex w-full items-center gap-2.5 rounded-lg px-2.5 py-2 text-sm font-medium text-destructive transition-colors hover:bg-destructive/10"
						>
							<LogOut class="size-4" />
							<span>{i18n.t('nav.logout')}</span>
						</button>
					</div>
				</div>
			{/if}

			<button
				type="button"
				onclick={() => (profileMenuOpen = !profileMenuOpen)}
				title={sidebarCollapsed ? auth.displayName : undefined}
				class="flex w-full items-center overflow-hidden rounded-lg p-1.5 text-left transition-colors hover:bg-sidebar-accent"
			>
				<div
					class="flex size-9 shrink-0 items-center justify-center overflow-hidden rounded-full bg-primary/15 text-xs font-bold text-primary"
				>
					{#if auth.user?.image}
						<img
							src="/api/v1/users/image/{auth.user.image}"
							alt={auth.displayName}
							class="size-full object-cover"
						/>
					{:else}
						{userInitials}
					{/if}
				</div>

				<div
					class="flex min-w-0 flex-1 items-center justify-between gap-2 overflow-hidden whitespace-nowrap transition-[max-width,opacity,margin] duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] {sidebarCollapsed
						? 'lg:ml-0 lg:max-w-0 lg:opacity-0'
						: 'ml-2.5 max-w-[180px] opacity-100'}"
				>
					<div class="min-w-0 flex-1">
						<p class="truncate text-sm font-semibold text-sidebar-foreground">{auth.displayName}</p>
						<p class="truncate text-xs text-sidebar-foreground/65">
							{auth.user?.email ?? auth.user?.login}
						</p>
					</div>
					<div class="flex shrink-0 items-center gap-1">
						<Badge variant="secondary">{roleLabel}</Badge>
						<ChevronUp
							class="size-4 text-sidebar-foreground/60 transition-transform duration-200 {profileMenuOpen
								? 'rotate-180'
								: ''}"
						/>
					</div>
				</div>
			</button>
		</div>
	</aside>

	<!-- Main Content -->
	<div class="flex min-w-0 flex-1 flex-col">
		<header
			class="sticky top-0 z-20 flex h-16 items-center justify-between gap-3 border-b bg-background/95 px-4 backdrop-blur lg:px-6"
		>
			<div class="flex min-w-0 flex-1 items-center gap-3">
				<Button
					variant="ghost"
					size="icon"
					class="min-h-11 min-w-11 shrink-0 lg:hidden"
					onclick={() => (mobileMenuOpen = true)}
					aria-label="Buka menu"
				>
					<Menu class="size-5" />
				</Button>
				<h1 class="truncate text-sm font-semibold text-foreground sm:text-base">
					{branding.headerDisplay}
				</h1>
			</div>
			<div class="flex shrink-0 items-center gap-1">
				{#if desktopForced}
					<Button
						variant="outline"
						size="sm"
						onclick={switchToMobile}
						title="Kembali ke Tampilan Mobile"
						aria-label="Kembali ke Tampilan Mobile"
						class="min-h-11 px-2.5 text-xs lg:min-h-8"
					>
						<Smartphone class="size-4 sm:mr-1" />
						<span class="hidden sm:inline">Mobile</span>
					</Button>
				{/if}

				<ThemeToggle />

				<Button
					variant="ghost"
					size="icon"
					class="min-h-11 min-w-11 shrink-0 lg:size-8 lg:min-h-8 lg:min-w-8"
					onclick={() => notifications.toggleSound()}
					title={notifications.soundEnabled ? 'Suara notifikasi aktif' : 'Suara notifikasi dimatikan'}
					aria-label={notifications.soundEnabled ? 'Matikan suara notifikasi' : 'Aktifkan suara notifikasi'}
				>
					{#if notifications.soundEnabled}
						<Volume2 class="size-4 text-primary" />
					{:else}
						<VolumeX class="size-4 text-muted-foreground" />
					{/if}
				</Button>
			</div>
		</header>

		<main class="@container flex-1 p-4 sm:p-5 lg:p-6">
			{@render children()}
		</main>
	</div>
</div>

<NotificationToaster />
<SuccessToastHost />
<AiChatWidget />
