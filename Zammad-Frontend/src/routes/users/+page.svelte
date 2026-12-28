<script lang="ts">
	import { onDestroy, onMount } from 'svelte';
	import { slide } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { api, ApiError } from '#lib/api/client.js';
	import { branding } from '#lib/stores/branding.svelte.js';
	import {
		getBannerBackgroundStyle,
		isBannerDark,
		type ProfileBanner
	} from '#lib/utils/profile-banner.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import {
		AlertCircle,
		ChevronDown,
		Headset,
		Loader2,
		RefreshCw,
		Search,
		Star,
		Ticket,
		UserCheck,
		Users
	} from '@lucide/svelte';

	interface OverviewTicket {
		id: number;
		number: string;
		title: string;
		state?: string | null;
		priority?: string | null;
		customer_name?: string | null;
		owner_name?: string | null;
		updated_at?: string | null;
	}

	interface OverviewUser {
		id: number;
		fullname: string;
		email?: string | null;
		role_name: string;
		is_staff: boolean;
		active: boolean;
		image?: string | null;
		department?: string | null;
		online: boolean;
		last_seen?: string | null;
		last_login?: string | null;
		banner?: Partial<ProfileBanner> | null;
		average_rating?: number;
		total_ratings?: number;
		active_ticket_count: number;
		active_tickets: OverviewTicket[];
	}

	interface UsersOverviewResponse {
		server_time?: string;
		summary: {
			total_active_users: number;
			online_users: number;
			total_staff: number;
			busy_staff: number;
			total_customers: number;
			customers_with_active_tickets: number;
			total_active_tickets: number;
		};
		staff: OverviewUser[];
		customers: OverviewUser[];
	}

	const SEVEN_DAYS_MS = 7 * 24 * 60 * 60 * 1000;
	const POLL_INTERVAL_MS = 10_000;

	let data = $state<UsersOverviewResponse | null>(null);
	let loading = $state(true);
	let refreshing = $state(false);
	let errorMessage = $state<string | null>(null);
	let lastUpdatedAt = $state<Date | null>(null);
	let nowTick = $state(Date.now());

	let activeTab = $state<'all' | 'staff' | 'customers'>('all');
	let search = $state('');
	let onlyActiveTickets = $state(false);
	let expandedUserIds = $state<Record<number, boolean>>({});

	function toggleTicketDropdown(userId: number) {
		expandedUserIds = {
			...expandedUserIds,
			[userId]: !expandedUserIds[userId]
		};
	}

	let pollTimer: ReturnType<typeof setInterval> | null = null;
	let clockTimer: ReturnType<typeof setInterval> | null = null;

	function initials(value: string): string {
		const parts = value.trim().split(/\s+/);
		if (parts.length >= 2) return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
		return value.slice(0, 2).toUpperCase() || 'U';
	}

	function stateBadgeClass(state?: string | null): string {
		const s = (state ?? '').toLowerCase();
		if (s === 'open' || s === 'new' || s === 'baru') {
			return 'border-amber-500/30 bg-amber-500/10 text-amber-700 dark:text-amber-300';
		}
		if (s.includes('pending')) {
			return 'border-blue-500/30 bg-blue-500/10 text-blue-700 dark:text-blue-300';
		}
		return 'border-border bg-muted text-muted-foreground';
	}

	function formatLastSeen(user: OverviewUser, nowMs: number): string {
		if (user.online) return 'Aktif sekarang';
		const raw = user.last_seen ?? user.last_login;
		if (!raw) return 'Belum pernah login';

		const dt = new Date(raw);
		if (Number.isNaN(dt.getTime())) return '—';

		const diffMs = Math.max(0, nowMs - dt.getTime());
		if (diffMs > SEVEN_DAYS_MS) return 'Lama offline';

		const timeStr = dt.toLocaleTimeString('id-ID', {
			hour: '2-digit',
			minute: '2-digit'
		});
		const diffMin = Math.floor(diffMs / 60_000);
		if (diffMin < 1) return 'Baru saja';
		if (diffMin < 60) return `${diffMin} mnt lalu • ${timeStr}`;

		const diffHours = Math.floor(diffMin / 60);
		if (diffHours < 24) return `${diffHours} jam lalu • ${timeStr}`;

		const diffDays = Math.floor(diffHours / 24);
		return `${diffDays} hari lalu • ${timeStr}`;
	}

	async function loadOverview(silent = false) {
		if (silent) refreshing = true;
		else loading = true;
		if (!silent) errorMessage = null;
		try {
			data = await api.get<UsersOverviewResponse>('/api/v1/users_overview');
			lastUpdatedAt = new Date();
			errorMessage = null;
		} catch (err) {
			if (!silent) {
				errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat daftar pengguna.';
			}
		} finally {
			loading = false;
			refreshing = false;
		}
	}

	const combinedUsers = $derived.by(() => {
		const staff = data?.staff ?? [];
		const customers = data?.customers ?? [];
		const base =
			activeTab === 'staff' ? staff : activeTab === 'customers' ? customers : [...staff, ...customers];

		const q = search.trim().toLowerCase();
		return base
			.filter((u) => {
				if (onlyActiveTickets && u.active_ticket_count === 0) return false;
				if (!q) return true;
				const matchUser =
					u.fullname.toLowerCase().includes(q) ||
					(u.email ?? '').toLowerCase().includes(q) ||
					(u.department ?? '').toLowerCase().includes(q) ||
					u.role_name.toLowerCase().includes(q);
				const matchTicket = u.active_tickets.some(
					(t) => t.number.toLowerCase().includes(q) || t.title.toLowerCase().includes(q)
				);
				return matchUser || matchTicket;
			})
			.sort((a, b) => {
				if (a.online !== b.online) return a.online ? -1 : 1;
				if (a.active_ticket_count !== b.active_ticket_count) {
					return b.active_ticket_count - a.active_ticket_count;
				}
				return a.fullname.localeCompare(b.fullname, 'id');
			});
	});

	onMount(() => {
		void loadOverview();
		pollTimer = setInterval(() => {
			if (typeof document !== 'undefined' && document.visibilityState === 'hidden') return;
			void loadOverview(true);
		}, POLL_INTERVAL_MS);
		clockTimer = setInterval(() => {
			nowTick = Date.now();
		}, 30_000);
	});

	onDestroy(() => {
		if (pollTimer) clearInterval(pollTimer);
		if (clockTimer) clearInterval(clockTimer);
	});
</script>

<svelte:head>
	<title>Pengguna — {branding.config.app_name}</title>
</svelte:head>

<div class="@container space-y-5">
	<!-- Page Header -->
	<div class="flex flex-wrap items-center justify-between gap-3">
		<div>
			<h2 class="text-2xl font-bold tracking-tight">Pengguna</h2>
			<p class="text-sm text-muted-foreground">
				Pantau status online, aktivitas login, dan tiket berjalan agen maupun customer.
			</p>
		</div>
		<div class="flex items-center gap-2">
			<span
				class="inline-flex items-center gap-1.5 rounded-lg border border-emerald-500/30 bg-emerald-500/10 px-2.5 py-1.5 text-[11px] font-medium text-emerald-700 dark:text-emerald-300"
				title="Diperbarui otomatis setiap 10 detik"
			>
				<span class="relative flex size-2">
					<span class="absolute inline-flex h-full w-full animate-ping rounded-full bg-emerald-400 opacity-75"></span>
					<span class="relative inline-flex size-2 rounded-full bg-emerald-500"></span>
				</span>
				<span>Live</span>
				{#if lastUpdatedAt}
					<span class="font-mono text-[10px] opacity-80">
						{lastUpdatedAt.toLocaleTimeString('id-ID', {
							hour: '2-digit',
							minute: '2-digit',
							second: '2-digit'
						})}
					</span>
				{/if}
			</span>
			<Button
				variant="outline"
				size="sm"
				disabled={refreshing || loading}
				onclick={() => loadOverview(true)}
				class="gap-1.5"
			>
				<RefreshCw class="size-3.5 {refreshing ? 'animate-spin' : ''}" />
				<span>Muat Ulang</span>
			</Button>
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

	<!-- Summary KPI Cards -->
	<div class="grid gap-3.5 @md:grid-cols-3">
		<Card.Root>
			<Card.Content class="flex items-center justify-between p-4">
				<div>
					<p class="text-xs font-medium text-muted-foreground">Total Pengguna Aktif</p>
					<p class="mt-1 text-2xl font-bold text-foreground">
						{data?.summary.total_active_users ?? '—'}
					</p>
					<p class="mt-0.5 text-[11px] text-emerald-600 dark:text-emerald-400">
						{data ? `${data.summary.online_users} sedang online` : 'Memuat...'}
					</p>
				</div>
				<div class="flex size-10 items-center justify-center rounded-xl bg-muted text-foreground">
					<Users class="size-5" />
				</div>
			</Card.Content>
		</Card.Root>

		<Card.Root>
			<Card.Content class="flex items-center justify-between p-4">
				<div>
					<p class="text-xs font-medium text-muted-foreground">Agen &amp; Admin Aktif</p>
					<p class="mt-1 text-2xl font-bold text-foreground">
						{data?.summary.total_staff ?? '—'}
					</p>
					<p class="mt-0.5 text-[11px] text-primary">
						{data ? `${data.summary.busy_staff} sedang mengerjakan tiket` : 'Memuat...'}
					</p>
				</div>
				<div class="flex size-10 items-center justify-center rounded-xl bg-primary/10 text-primary">
					<Headset class="size-5" />
				</div>
			</Card.Content>
		</Card.Root>

		<Card.Root>
			<Card.Content class="flex items-center justify-between p-4">
				<div>
					<p class="text-xs font-medium text-muted-foreground">Customer Aktif</p>
					<p class="mt-1 text-2xl font-bold text-foreground">
						{data?.summary.total_customers ?? '—'}
					</p>
					<p class="mt-0.5 text-[11px] text-blue-600 dark:text-blue-400">
						{data
							? `${data.summary.customers_with_active_tickets} memiliki tiket berjalan`
							: 'Memuat...'}
					</p>
				</div>
				<div class="flex size-10 items-center justify-center rounded-xl bg-blue-500/10 text-blue-600 dark:text-blue-400">
					<UserCheck class="size-5" />
				</div>
			</Card.Content>
		</Card.Root>
	</div>

	<!-- Filter Bar -->
	<div class="flex flex-col gap-3 @lg:flex-row @lg:items-center @lg:justify-between">
		<div class="inline-flex w-fit rounded-lg border bg-card p-1">
			<button
				type="button"
				onclick={() => (activeTab = 'all')}
				class="rounded-md px-3 py-1.5 text-xs font-medium transition-colors {activeTab === 'all'
					? 'bg-primary text-primary-foreground'
					: 'text-muted-foreground hover:text-foreground'}"
			>
				Semua ({(data?.staff.length ?? 0) + (data?.customers.length ?? 0)})
			</button>
			<button
				type="button"
				onclick={() => (activeTab = 'staff')}
				class="rounded-md px-3 py-1.5 text-xs font-medium transition-colors {activeTab === 'staff'
					? 'bg-primary text-primary-foreground'
					: 'text-muted-foreground hover:text-foreground'}"
			>
				Agen &amp; Admin ({data?.staff.length ?? 0})
			</button>
			<button
				type="button"
				onclick={() => (activeTab = 'customers')}
				class="rounded-md px-3 py-1.5 text-xs font-medium transition-colors {activeTab === 'customers'
					? 'bg-primary text-primary-foreground'
					: 'text-muted-foreground hover:text-foreground'}"
			>
				Customer ({data?.customers.length ?? 0})
			</button>
		</div>

		<div class="flex flex-wrap items-center gap-2">
			<div class="relative w-full @lg:w-64">
				<Search class="pointer-events-none absolute top-1/2 left-3 size-3.5 -translate-y-1/2 text-muted-foreground" />
				<Input
					bind:value={search}
					placeholder="Cari nama, email, atau #tiket..."
					class="h-9 pl-8 text-xs"
				/>
			</div>
			<button
				type="button"
				onclick={() => (onlyActiveTickets = !onlyActiveTickets)}
				class="inline-flex h-9 items-center gap-1.5 rounded-lg border px-3 text-xs font-medium transition-colors {onlyActiveTickets
					? 'border-primary bg-primary/10 text-primary'
					: 'bg-card text-muted-foreground hover:text-foreground'}"
			>
				<Ticket class="size-3.5" />
				<span>Ada Tiket Berjalan</span>
			</button>
		</div>
	</div>

	<!-- Users Table -->
	{#if loading}
		<Card.Root>
			<Card.Content class="flex items-center justify-center gap-2.5 py-14 text-sm text-muted-foreground">
				<Loader2 class="size-4 animate-spin text-primary" />
				<span>Memuat data pengguna aktif...</span>
			</Card.Content>
		</Card.Root>
	{:else if combinedUsers.length === 0}
		<div class="rounded-xl border border-dashed bg-card py-12 text-center text-xs text-muted-foreground">
			Tidak ada pengguna yang cocok dengan filter.
		</div>
	{:else}
		<Card.Root class="overflow-hidden">
			<div class="overflow-x-auto">
				<table class="w-full min-w-[760px] border-collapse text-left text-xs">
					<thead class="border-b bg-muted/40 text-[11px] font-semibold tracking-wide text-muted-foreground uppercase">
						<tr>
							<th class="px-4 py-3">Pengguna</th>
							<th class="px-4 py-3">Role</th>
							<th class="px-4 py-3">Status</th>
							<th class="px-4 py-3">Terakhir Online</th>
							<th class="px-4 py-3">Tiket Berjalan</th>
						</tr>
					</thead>
					<tbody class="divide-y">
						{#each combinedUsers as user (user.id)}
							{@const darkBanner = isBannerDark(user.banner)}
							<tr class="transition-colors hover:bg-muted/30">
								<!-- User cell with mini banner preview strip -->
								<td class="px-4 py-2.5">
									<a
										href="/users/{user.id}"
										class="relative flex min-w-[230px] items-center gap-3 overflow-hidden rounded-xl border px-3 py-2 transition-opacity hover:opacity-90"
										style={getBannerBackgroundStyle(user.banner)}
									>
										{#if darkBanner}
											<div
												class="pointer-events-none absolute inset-0 bg-gradient-to-r from-black/75 via-black/45 to-black/30"
												aria-hidden="true"
											></div>
										{/if}
										<div class="relative z-10 shrink-0">
											<div
												class="flex size-9 items-center justify-center overflow-hidden rounded-full border-2 {darkBanner
													? 'border-white/80'
													: 'border-border'} bg-muted text-[11px] font-bold text-primary"
											>
												{#if user.image}
													<img
														src="/api/v1/users/image/{user.image}"
														alt={user.fullname}
														class="size-full object-cover"
													/>
												{:else}
													{initials(user.fullname)}
												{/if}
											</div>
											<span
												class="absolute -right-0.5 -bottom-0.5 size-2.5 rounded-full border-2 {darkBanner
													? 'border-black/70'
													: 'border-card'} {user.online ? 'bg-emerald-500' : 'bg-zinc-400'}"
												title={user.online ? 'Online' : 'Offline'}
											></span>
										</div>
										<div class="relative z-10 min-w-0 flex-1">
											<p
												class="truncate text-xs font-semibold {darkBanner
													? 'text-white drop-shadow-xs'
													: 'text-foreground'}"
											>
												{user.fullname}
											</p>
											<p
												class="truncate text-[11px] {darkBanner
													? 'text-white/80'
													: 'text-muted-foreground'}"
											>
												{user.email || user.department || '—'}
											</p>
										</div>
									</a>
								</td>

								<!-- Role + Staff Rating -->
								<td class="px-4 py-2.5 whitespace-nowrap">
									<div class="flex flex-col items-start gap-1">
										<Badge
											variant={user.is_staff ? 'default' : 'secondary'}
											class="h-5 px-2 text-[10px] {user.is_staff
												? 'bg-primary text-primary-foreground'
												: ''}"
										>
											{user.role_name}
										</Badge>
										{#if user.is_staff && (user.total_ratings ?? 0) > 0}
											<span class="inline-flex items-center gap-0.5 text-[11px] font-medium text-amber-600 dark:text-amber-400">
												<Star class="size-3 fill-amber-400 text-amber-500" />
												{(user.average_rating ?? 0).toFixed(1)}
											</span>
										{/if}
									</div>
								</td>

								<!-- Online / Offline Status -->
								<td class="px-4 py-2.5 whitespace-nowrap">
									{#if user.online}
										<span class="inline-flex items-center gap-1.5 rounded-full border border-emerald-500/30 bg-emerald-500/10 px-2.5 py-0.5 text-[11px] font-semibold text-emerald-700 dark:text-emerald-300">
											<span class="size-1.5 rounded-full bg-emerald-500"></span>
											Online
										</span>
									{:else}
										<span class="inline-flex items-center gap-1.5 rounded-full border bg-muted/60 px-2.5 py-0.5 text-[11px] font-medium text-muted-foreground">
											<span class="size-1.5 rounded-full bg-zinc-400"></span>
											Offline
										</span>
									{/if}
								</td>

								<!-- Last Seen -->
								<td class="px-4 py-2.5 whitespace-nowrap text-muted-foreground">
									{formatLastSeen(user, nowTick)}
								</td>

								<!-- Active Tickets (compact dropdown when > 1) -->
								<td class="w-[290px] max-w-[300px] px-4 py-2.5 align-top">
									{#if user.active_tickets.length === 0}
										<span class="inline-block py-1.5 text-[11px] text-muted-foreground">
											{user.is_staff ? 'Standby' : 'Tidak ada tiket'}
										</span>
									{:else if user.active_tickets.length === 1}
										{@const t = user.active_tickets[0]}
										<a
											href="/tickets/{t.id}"
											title="{t.title}{t.state ? ` (${t.state})` : ''}"
											class="inline-flex w-full items-center gap-1.5 rounded-md border px-2.5 py-1 text-[11px] transition-colors hover:border-primary/50 {stateBadgeClass(t.state)}"
										>
											<span class="shrink-0 font-mono font-semibold">#{t.number}</span>
											<span class="truncate">{t.title}</span>
										</a>
									{:else}
										{@const isExpanded = Boolean(expandedUserIds[user.id])}
										<div class="w-full space-y-1.5">
											<button
												type="button"
												onclick={() => toggleTicketDropdown(user.id)}
												class="flex w-full items-center justify-between gap-2 rounded-lg border bg-muted/40 px-2.5 py-1.5 text-[11px] font-medium text-foreground transition-colors hover:border-primary/40 hover:bg-muted/70"
											>
												<span class="inline-flex items-center gap-1.5 truncate">
													<Ticket class="size-3 shrink-0 text-primary" />
													<span>{user.active_ticket_count} tiket berjalan</span>
												</span>
												<ChevronDown
													class="size-3.5 shrink-0 text-muted-foreground transition-transform duration-200 {isExpanded
														? 'rotate-180'
														: ''}"
												/>
											</button>

											{#if isExpanded}
												<div
													transition:slide={{ duration: 200, easing: cubicOut }}
													class="space-y-1 overflow-hidden rounded-lg border bg-card p-1.5 shadow-xs"
												>
													{#each user.active_tickets as t (t.id)}
														<a
															href="/tickets/{t.id}"
															title="{t.title}{t.state ? ` (${t.state})` : ''}"
															class="flex items-center justify-between gap-2 rounded-md border px-2 py-1 text-[11px] transition-colors hover:border-primary/50 {stateBadgeClass(t.state)}"
														>
															<span class="min-w-0 truncate">
																<span class="mr-1 font-mono font-semibold">#{t.number}</span>
																<span>{t.title}</span>
															</span>
															{#if t.state}
																<span class="shrink-0 text-[10px] opacity-80">{t.state}</span>
															{/if}
														</a>
													{/each}
												</div>
											{/if}
										</div>
									{/if}
								</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		</Card.Root>
	{/if}
</div>
