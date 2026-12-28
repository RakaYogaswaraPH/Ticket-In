<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { fade, scale } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { formatPriorityLabel } from '#lib/utils.js';
	import type {
		ActivityStreamItem,
		TicketOpenCountResponse,
		ZammadTicket
	} from '#lib/types/zammad.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import {
		Activity,
		AlertCircle,
		ArrowRight,
		ArrowUpRight,
		CheckCircle2,
		CircleDot,
		Clock3,
		FolderOpen,
		Hourglass,
		Inbox,
		Layers,
		LogIn,
		MessageSquareText,
		RefreshCw,
		Star,
		Ticket,
		TicketCheck,
		TicketPlus,
		Trash2,
		UserCog,
		UserRound
	} from '@lucide/svelte';

	// Staff (Admin/Agent) state
	let metrics = $state<TicketOpenCountResponse | null>(null);
	let activities = $state<ActivityStreamItem[]>([]);
	let recentTickets = $state<ZammadTicket[]>([]);
	let loadingMetrics = $state(true);
	let loadingActivities = $state(true);
	let loadingRecentTickets = $state(true);
	let clearingActivity = $state(false);
	let showClearConfirm = $state(false);

	// Customer state
	let myTickets = $state<ZammadTicket[]>([]);
	let loadingMyTickets = $state(true);

	let errorMessage = $state<string | null>(null);
	let lastUpdated = $state<string>('');

	function markUpdated() {
		lastUpdated = new Date().toLocaleTimeString('id-ID', {
			hour: '2-digit',
			minute: '2-digit',
			second: '2-digit'
		});
	}

	async function loadStaffMetrics() {
		loadingMetrics = true;
		try {
			metrics = await api.get<TicketOpenCountResponse>('/api/v1/ticket_open_count');
			markUpdated();
			errorMessage = null;
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat metrik dashboard.';
		} finally {
			loadingMetrics = false;
		}
	}

	async function loadStaffRecentTickets() {
		loadingRecentTickets = true;
		try {
			const res = await api.get<ZammadTicket[]>(
				'/api/v1/tickets?expand=true&sort_by=updated_at&order_by=desc&per_page=7'
			);
			recentTickets = Array.isArray(res) ? res : [];
		} catch {
			recentTickets = [];
		} finally {
			loadingRecentTickets = false;
		}
	}

	async function loadActivities() {
		loadingActivities = true;
		try {
			activities = await api.get<ActivityStreamItem[]>(
				'/api/v1/activity_stream?limit=12&expand=true'
			);
		} catch {
			activities = [];
		} finally {
			loadingActivities = false;
		}
	}

	async function loadCustomerTickets() {
		loadingMyTickets = true;
		try {
			const res = await api.get<ZammadTicket[]>(
				'/api/v1/tickets?expand=true&sort_by=updated_at&order_by=desc&per_page=20'
			);
			myTickets = Array.isArray(res) ? res : [];
			markUpdated();
			errorMessage = null;
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat tiket Anda.';
		} finally {
			loadingMyTickets = false;
		}
	}

	const myActiveCount = $derived(
		myTickets.filter((t) => (t.state ?? '').toLowerCase() !== 'closed').length
	);
	const myClosedCount = $derived(
		myTickets.filter((t) => (t.state ?? '').toLowerCase() === 'closed').length
	);

	async function refreshAll() {
		if (auth.isAgent) {
			await Promise.all([loadStaffMetrics(), loadStaffRecentTickets(), loadActivities()]);
		} else {
			await loadCustomerTickets();
		}
	}

	async function handleClearActivity() {
		if (activities.length === 0) return;
		clearingActivity = true;
		try {
			await api.post('/api/v1/activity_stream/clear');
			activities = [];
			showClearConfirm = false;
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menghapus log aktivitas.';
		} finally {
			clearingActivity = false;
		}
	}

	function formatActivityTime(iso?: string): string {
		if (!iso) return '-';
		const d = new Date(iso);
		if (Number.isNaN(d.getTime())) return iso;
		return d.toLocaleString('id-ID', {
			day: '2-digit',
			month: 'short',
			hour: '2-digit',
			minute: '2-digit'
		});
	}

	function ticketStateVisual(rawState?: string) {
		const s = (rawState ?? '').toLowerCase();
		if (s === 'new') {
			return {
				icon: CircleDot,
				boxClass: 'border-primary/20 bg-accent text-primary',
				badgeClass: 'bg-primary text-primary-foreground'
			};
		}
		if (s === 'closed') {
			return {
				icon: CheckCircle2,
				boxClass: 'border-emerald-500/25 bg-emerald-500/10 text-emerald-600 dark:text-emerald-400',
				badgeClass: 'bg-emerald-500/12 text-emerald-700 dark:text-emerald-300 border border-emerald-500/25'
			};
		}
		if (s.includes('pending')) {
			return {
				icon: Hourglass,
				boxClass: 'border-amber-500/25 bg-amber-500/10 text-amber-600 dark:text-amber-400',
				badgeClass: 'bg-amber-500/12 text-amber-700 dark:text-amber-300 border border-amber-500/25'
			};
		}
		return {
			icon: Clock3,
			boxClass: 'border-blue-500/25 bg-blue-500/10 text-blue-600 dark:text-blue-400',
			badgeClass: 'bg-blue-500/12 text-blue-700 dark:text-blue-300 border border-blue-500/25'
		};
	}

	function activityVisual(item: ActivityStreamItem) {
		const t = (item.type ?? '').toLowerCase();
		const obj = (item.object ?? '').toLowerCase();

		if (t.includes('session')) {
			return {
				icon: LogIn,
				boxClass: 'border-emerald-500/25 bg-emerald-500/10 text-emerald-600 dark:text-emerald-400',
				typeLabel: 'Sesi masuk'
			};
		}
		if (obj.includes('article') || t.includes('note')) {
			return {
				icon: MessageSquareText,
				boxClass: 'border-blue-500/25 bg-blue-500/10 text-blue-600 dark:text-blue-400',
				typeLabel: 'Balasan tiket'
			};
		}
		if (obj.includes('ticket') && t === 'create') {
			return {
				icon: TicketPlus,
				boxClass: 'border-primary/25 bg-accent text-primary',
				typeLabel: 'Tiket dibuat'
			};
		}
		if (obj.includes('ticket')) {
			return {
				icon: TicketCheck,
				boxClass: 'border-border bg-muted/60 text-foreground/80',
				typeLabel: t === 'update' ? 'Tiket diperbarui' : item.type || 'Aktivitas tiket'
			};
		}
		return {
			icon: UserCog,
			boxClass: 'border-amber-500/25 bg-amber-500/10 text-amber-700 dark:text-amber-400',
			typeLabel: t === 'create' ? 'Data dibuat' : t === 'update' ? 'Data diperbarui' : item.type || 'Sistem'
		};
	}

	onMount(() => {
		void refreshAll();
		const handleTicketUpdated = () => {
			void refreshAll();
		};
		window.addEventListener('brisk:ticket-updated', handleTicketUpdated);

		const interval = setInterval(() => {
			if (auth.isAgent) {
				void loadStaffMetrics();
				void loadStaffRecentTickets();
			} else {
				void loadCustomerTickets();
			}
		}, 30000);

		return () => {
			clearInterval(interval);
			window.removeEventListener('brisk:ticket-updated', handleTicketUpdated);
		};
	});
</script>

<svelte:head>
	<title>Dashboard — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-5">
	<!-- Header Toolbar -->
	<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-2xl font-bold tracking-tight">Dashboard</h2>
			<p class="text-sm text-muted-foreground">
				{auth.isAgent
					? `Halo, ${auth.displayName} — ringkasan operasional layanan hari ini.`
					: `Halo, ${auth.displayName} — pantau perkembangan laporan tiket Anda.`}
			</p>
		</div>

		<div class="flex shrink-0 flex-wrap items-center gap-2">
			{#if lastUpdated}
				<span
					class="inline-flex items-center gap-1.5 rounded-lg border bg-card px-2.5 py-1.5 text-xs text-muted-foreground"
				>
					<Clock3 class="size-3.5 text-primary" />
					{lastUpdated}
				</span>
			{/if}

			{#if !auth.isAgent}
				<Button href="/tickets/new" size="sm">
					<TicketPlus class="mr-1.5 size-4" />
					Buat Tiket
				</Button>
			{/if}

			<Button
				variant="outline"
				size="sm"
				onclick={refreshAll}
				disabled={auth.isAgent ? loadingMetrics : loadingMyTickets}
				class="bg-card"
			>
				<RefreshCw
					class="mr-1.5 size-3.5 {(auth.isAgent ? loadingMetrics : loadingMyTickets)
						? 'animate-spin'
						: ''}"
				/>
				Muat Ulang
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

	{#if auth.isAgent}
		<!-- =====================================================================
		     STAFF 3-COLUMN KPI ROW
		     ===================================================================== -->
		<div class="grid gap-4 @lg:grid-cols-2 @3xl:grid-cols-3">
			{#if loadingMetrics && !metrics}
				{#each [1, 2, 3] as card (card)}
					<div class="space-y-3 rounded-2xl border bg-card p-5">
						<div class="flex items-center justify-between">
							<Skeleton class="h-4 w-28" />
							<Skeleton class="size-9 rounded-xl" />
						</div>
						<Skeleton class="h-8 w-20" />
						<Skeleton class="h-3 w-36" />
					</div>
				{/each}
			{:else}
				<!-- 1. Total Tiket Masuk -->
				<a
					href="/tickets"
					class="group flex flex-col justify-between rounded-2xl border bg-card p-5 transition-colors hover:border-primary/40"
				>
					<div class="flex items-start justify-between gap-3">
						<div>
							<p class="text-xs font-medium text-muted-foreground">Total Tiket Masuk</p>
							<div class="mt-2 text-3xl font-bold tracking-tight text-foreground">
								{metrics ? metrics.total_count.toLocaleString('id-ID') : '—'}
							</div>
						</div>
						<div
							class="flex size-10 shrink-0 items-center justify-center rounded-xl border border-primary/20 bg-accent text-primary"
						>
							<Inbox class="size-5" />
						</div>
					</div>
					<div class="mt-4 flex items-center justify-between border-t pt-2.5 text-xs text-muted-foreground">
						<span>Seluruh tiket tercatat</span>
						<ArrowUpRight class="size-3.5 transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5 group-hover:text-primary" />
					</div>
				</a>

				<!-- 2. Tiket Dalam Proses -->
				<a
					href="/tickets"
					class="group flex flex-col justify-between rounded-2xl border bg-card p-5 transition-colors hover:border-blue-400/50"
				>
					<div class="flex items-start justify-between gap-3">
						<div>
							<p class="text-xs font-medium text-muted-foreground">Tiket Dalam Proses</p>
							<div class="mt-2 text-3xl font-bold tracking-tight text-blue-600 dark:text-blue-400">
								{metrics ? metrics.open_count.toLocaleString('id-ID') : '—'}
							</div>
						</div>
						<div
							class="flex size-10 shrink-0 items-center justify-center rounded-xl border border-blue-500/25 bg-blue-500/10 text-blue-600 dark:text-blue-400"
						>
							<FolderOpen class="size-5" />
						</div>
					</div>
					<div class="mt-4 flex items-center justify-between border-t pt-2.5 text-xs text-muted-foreground">
						<span class="inline-flex items-center gap-1.5">
							<span class="size-1.5 rounded-full bg-blue-500"></span>
							Sinkron tiap 30 detik
						</span>
						<ArrowUpRight class="size-3.5 transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5 group-hover:text-blue-500" />
					</div>
				</a>

				<!-- 3. Performa Rating Agen -->
				<a
					href="/ratings"
					class="group flex flex-col justify-between rounded-2xl border bg-card p-5 transition-colors hover:border-amber-400/50 @lg:col-span-2 @3xl:col-span-1"
				>
					<div class="flex items-start justify-between gap-3">
						<div>
							<p class="text-xs font-medium text-muted-foreground">Performa Rating Saya</p>
							<div class="mt-2 flex items-baseline gap-1.5">
								<span class="text-3xl font-bold tracking-tight text-foreground">
									{metrics ? metrics.agent_rating.toFixed(1) : '—'}
								</span>
								<span class="text-xs font-medium text-muted-foreground">/ 5.0</span>
							</div>
						</div>
						<div
							class="flex size-10 shrink-0 items-center justify-center rounded-xl border border-amber-500/25 bg-amber-500/10 text-amber-600 dark:text-amber-400"
						>
							<Star class="size-5 fill-amber-400 text-amber-500" />
						</div>
					</div>
					<div class="mt-4 flex items-center justify-between border-t pt-2.5 text-xs text-muted-foreground">
						<span>{metrics ? `${metrics.agent_total_reviews} ulasan diterima` : 'Memuat...'}</span>
						<ArrowUpRight class="size-3.5 transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5 group-hover:text-amber-500" />
					</div>
				</a>
			{/if}
		</div>

		<!-- =====================================================================
		     STAFF 2-COLUMN WORKSPACE: RECENT TICKETS + ACTIVITY STREAM
		     ===================================================================== -->
		<div class="grid gap-5 @4xl:grid-cols-12">
			<!-- Left (7 cols): Antrean Tiket Terbaru -->
			<section class="flex flex-col rounded-2xl border bg-card p-5 @4xl:col-span-7">
				<div class="mb-4 flex items-center justify-between gap-3 border-b pb-3.5">
					<div class="flex items-center gap-2.5">
						<div
							class="flex size-8 items-center justify-center rounded-lg border border-primary/20 bg-accent text-primary"
						>
							<Ticket class="size-4" />
						</div>
						<div>
							<h3 class="text-sm font-semibold text-foreground">Antrean Tiket Terbaru</h3>
							<p class="text-xs text-muted-foreground">Tiket dengan aktivitas pembaruan terkini</p>
						</div>
					</div>
				</div>

				{#if loadingRecentTickets}
					<div class="space-y-2.5">
						{#each [1, 2, 3] as row (row)}
							<Skeleton class="h-13 w-full rounded-xl" />
						{/each}
					</div>
				{:else if recentTickets.length === 0}
					<div class="flex flex-1 flex-col items-center justify-center gap-2 py-12 text-center">
						<Inbox class="size-8 text-muted-foreground/60" />
						<p class="text-sm font-medium">Belum ada tiket</p>
						<p class="text-xs text-muted-foreground">Tiket masuk akan langsung muncul di sini.</p>
					</div>
				{:else}
					<div class="divide-y">
						{#each recentTickets.slice(0, 3) as t (t.id)}
							{@const vis = ticketStateVisual(t.state)}
							{@const StateIcon = vis.icon}
							<a
								href="/tickets/{t.id}"
								class="group -mx-2 flex items-center justify-between gap-3 rounded-xl px-2.5 py-2.5 transition-colors hover:bg-muted/60"
							>
								<div class="flex min-w-0 items-center gap-3">
									<div
										class="flex size-8.5 shrink-0 items-center justify-center rounded-lg border {vis.boxClass}"
									>
										<StateIcon class="size-4" />
									</div>
									<div class="min-w-0">
										<div class="flex items-center gap-2">
											<span class="font-mono text-xs font-semibold text-muted-foreground">
												#{t.number}
											</span>
											<span class="truncate text-sm font-medium text-foreground group-hover:text-primary">
												{t.title}
											</span>
										</div>
										<div class="mt-0.5 flex flex-wrap items-center gap-x-2.5 gap-y-0.5 text-[11px] text-muted-foreground">
											<span class="inline-flex items-center gap-1">
												<UserRound class="size-3" />
												{t.customer || 'Pelanggan'}
											</span>
											{#if t.group}
												<span class="inline-flex items-center gap-1">
													<Layers class="size-3" />
													{t.group}
												</span>
											{/if}
										</div>
									</div>
								</div>

								<div class="flex shrink-0 flex-col items-end gap-1">
									<span class="rounded-md px-2 py-0.5 text-[10px] font-semibold capitalize {vis.badgeClass}">
										{t.state ?? 'open'}
									</span>
									<span class="text-[11px] text-muted-foreground">
										{formatActivityTime(t.updated_at)}
									</span>
								</div>
							</a>
						{/each}
					</div>

					{#if recentTickets.length > 3}
						<div class="mt-3 border-t pt-3">
							<a
								href="/tickets"
								class="group inline-flex items-center gap-1.5 text-xs font-semibold text-primary transition-colors hover:text-accent-foreground"
							>
								<span>Lihat Semua Tiket</span>
								<ArrowRight class="size-3.5 transition-transform duration-200 group-hover:translate-x-1" />
							</a>
						</div>
					{/if}
				{/if}
			</section>

			<!-- Right (5 cols): Aktivitas Sistem -->
			<section class="flex flex-col rounded-2xl border bg-card p-5 @4xl:col-span-5">
				<div class="mb-4 flex items-center justify-between gap-3 border-b pb-3.5">
					<div class="flex items-center gap-2.5">
						<div
							class="flex size-8 items-center justify-center rounded-lg border bg-muted/60 text-foreground"
						>
							<Activity class="size-4 text-primary" />
						</div>
						<div>
							<h3 class="text-sm font-semibold text-foreground">Aktivitas Terbaru</h3>
							<p class="text-xs text-muted-foreground">Jejak kejadian sistem terkini</p>
						</div>
					</div>

					<Button
						variant="outline"
						size="sm"
						disabled={activities.length === 0 || clearingActivity}
						onclick={() => (showClearConfirm = true)}
						class="h-8 text-xs text-muted-foreground hover:border-destructive/40 hover:text-destructive"
					>
						<Trash2 class="mr-1.5 size-3.5" />
						Bersihkan
					</Button>
				</div>

				{#if loadingActivities}
					<div class="space-y-3">
						{#each [1, 2, 3, 4] as row (row)}
							<div class="flex items-center gap-3">
								<Skeleton class="size-8 rounded-lg" />
								<div class="flex-1 space-y-1.5">
									<Skeleton class="h-3.5 w-44" />
									<Skeleton class="h-3 w-28" />
								</div>
							</div>
						{/each}
					</div>
				{:else if activities.length === 0}
					<div class="flex flex-1 flex-col items-center justify-center gap-2 py-12 text-center">
						<Activity class="size-7 text-muted-foreground/50" />
						<p class="text-xs text-muted-foreground">Belum ada log aktivitas tercatat.</p>
					</div>
				{:else}
					<div class="divide-y">
						{#each activities.slice(0, 3) as item (item.id)}
							{@const av = activityVisual(item)}
							{@const ActIcon = av.icon}
							<div class="flex items-start gap-3 py-2.5 first:pt-0 last:pb-0">
								<div
									class="mt-0.5 flex size-8 shrink-0 items-center justify-center rounded-lg border {av.boxClass}"
								>
									<ActIcon class="size-3.5" />
								</div>
								<div class="min-w-0 flex-1">
									<div class="flex items-baseline justify-between gap-2">
										<p class="truncate text-xs font-semibold text-foreground">
											{item.title ?? `${item.object ?? 'Item'} #${item.o_id}`}
										</p>
										<span class="shrink-0 text-[10px] text-muted-foreground">
											{formatActivityTime(item.created_at)}
										</span>
									</div>
									<p class="mt-0.5 truncate text-[11px] text-muted-foreground">
										{item.created_by ?? 'Sistem'} • {av.typeLabel}
										{#if item.group}
											• {item.group}
										{/if}
									</p>
								</div>
							</div>
						{/each}
					</div>

					{#if activities.length > 3}
						<div class="mt-3 border-t pt-3">
							<a
								href="/activity-logs"
								class="group inline-flex items-center gap-1.5 text-xs font-semibold text-primary transition-colors hover:text-accent-foreground"
							>
								<span>Lihat Lebih Lengkap</span>
								<ArrowRight class="size-3.5 transition-transform duration-200 group-hover:translate-x-1" />
							</a>
						</div>
					{/if}
				{/if}
			</section>
		</div>
	{:else}
		<!-- =====================================================================
		     CUSTOMER PORTAL DASHBOARD
		     ===================================================================== -->
		<div class="grid gap-4 @lg:grid-cols-2 @3xl:grid-cols-3">
			{#if loadingMyTickets && myTickets.length === 0}
				{#each [1, 2, 3] as card (card)}
					<div class="space-y-2.5 rounded-2xl border bg-card p-5">
						<Skeleton class="h-4 w-32" />
						<Skeleton class="h-8 w-16" />
						<Skeleton class="h-3 w-40" />
					</div>
				{/each}
			{:else}
				<div class="rounded-2xl border bg-card p-5">
					<div class="flex items-start justify-between">
						<div>
							<p class="text-xs font-medium text-muted-foreground">Total Laporan Saya</p>
							<div class="mt-2 text-3xl font-bold tracking-tight">{myTickets.length}</div>
						</div>
						<div class="flex size-10 items-center justify-center rounded-xl border bg-muted/60 text-foreground">
							<Layers class="size-5" />
						</div>
					</div>
					<p class="mt-3 text-xs text-muted-foreground">Seluruh tiket yang pernah diajukan</p>
				</div>

				<div class="rounded-2xl border bg-card p-5">
					<div class="flex items-start justify-between">
						<div>
							<p class="text-xs font-medium text-muted-foreground">Sedang Ditangani</p>
							<div class="mt-2 text-3xl font-bold tracking-tight text-primary">
								{myActiveCount}
							</div>
						</div>
						<div
							class="flex size-10 items-center justify-center rounded-xl border border-primary/20 bg-accent text-primary"
						>
							<Clock3 class="size-5" />
						</div>
					</div>
					<p class="mt-3 text-xs text-muted-foreground">Dalam antrean atau proses pengerjaan</p>
				</div>

				<div class="rounded-2xl border bg-card p-5 @lg:col-span-2 @3xl:col-span-1">
					<div class="flex items-start justify-between">
						<div>
							<p class="text-xs font-medium text-muted-foreground">Selesai Ditangani</p>
							<div class="mt-2 text-3xl font-bold tracking-tight text-emerald-600 dark:text-emerald-400">
								{myClosedCount}
							</div>
						</div>
						<div
							class="flex size-10 items-center justify-center rounded-xl border border-emerald-500/25 bg-emerald-500/10 text-emerald-600 dark:text-emerald-400"
						>
							<CheckCircle2 class="size-5" />
						</div>
					</div>
					<p class="mt-3 text-xs text-muted-foreground">Kendala yang sudah diselesaikan</p>
				</div>
			{/if}
		</div>

		<section class="rounded-2xl border bg-card p-5">
			<div class="mb-4 flex items-center justify-between gap-4 border-b pb-3.5">
				<div class="flex items-center gap-2.5">
					<div
						class="flex size-8 items-center justify-center rounded-lg border border-primary/20 bg-accent text-primary"
					>
						<Ticket class="size-4" />
					</div>
					<div>
						<h3 class="text-sm font-semibold">Tiket Terbaru Saya</h3>
						<p class="text-xs text-muted-foreground">Daftar laporan kendala yang pernah Anda kirimkan</p>
					</div>
				</div>
			</div>

			{#if loadingMyTickets}
				<div class="space-y-2.5">
					{#each [1, 2, 3] as row (row)}
						<Skeleton class="h-12 w-full rounded-xl" />
					{/each}
				</div>
			{:else if myTickets.length === 0}
				<div class="flex flex-col items-center gap-2 py-10 text-center">
					<Inbox class="size-8 text-muted-foreground/60" />
					<p class="text-sm font-medium">Anda belum memiliki tiket</p>
					<p class="text-xs text-muted-foreground">
						Klik tombol <strong>Buat Tiket</strong> di kanan atas untuk mengirim laporan kendala.
					</p>
				</div>
			{:else}
				<div class="divide-y">
					{#each myTickets.slice(0, 3) as t (t.id)}
						{@const vis = ticketStateVisual(t.state)}
						{@const StateIcon = vis.icon}
						<a
							href="/tickets/{t.id}"
							class="group -mx-2 flex items-center justify-between gap-3 rounded-xl px-2.5 py-3 transition-colors hover:bg-muted/60"
						>
							<div class="flex min-w-0 items-center gap-3">
								<div
									class="flex size-8.5 shrink-0 items-center justify-center rounded-lg border {vis.boxClass}"
								>
									<StateIcon class="size-4" />
								</div>
								<div class="min-w-0">
									<div class="flex items-center gap-2">
										<span class="font-mono text-xs font-semibold text-primary">#{t.number}</span>
										<span class="truncate text-sm font-medium text-foreground group-hover:text-primary">
											{t.title}
										</span>
									</div>
									<p class="mt-0.5 text-xs text-muted-foreground">
										Prioritas: {formatPriorityLabel(t.priority)} • Diperbarui {formatActivityTime(t.updated_at)}
									</p>
								</div>
							</div>
							<Badge
								variant={(t.state ?? '').toLowerCase() === 'closed' ? 'secondary' : 'default'}
								class="shrink-0 capitalize"
							>
								{t.state ?? 'open'}
							</Badge>
						</a>
					{/each}
				</div>

				{#if myTickets.length > 3}
					<div class="mt-3 border-t pt-3">
						<a
							href="/tickets"
							class="group inline-flex items-center gap-1.5 text-xs font-semibold text-primary transition-colors hover:text-accent-foreground"
						>
							<span>Lihat Semua Tiket</span>
							<ArrowRight class="size-3.5 transition-transform duration-200 group-hover:translate-x-1" />
						</a>
					</div>
				{/if}
			{/if}
		</section>
	{/if}
</div>

{#if showClearConfirm && auth.isAgent}
	<div
		transition:fade={{ duration: 180 }}
		class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-[2px]"
	>
		<div transition:scale={{ start: 0.95, duration: 200, easing: cubicOut }} class="w-full max-w-md">
			<Card.Root class="w-full shadow-xl">
				<Card.Header>
					<Card.Title>Bersihkan Log Aktivitas?</Card.Title>
					<Card.Description>
						Seluruh catatan di Activity Stream akan dihapus permanen dari database.
					</Card.Description>
				</Card.Header>
				<Card.Footer class="flex justify-end gap-2">
					<Button
						variant="outline"
						onclick={() => (showClearConfirm = false)}
						disabled={clearingActivity}
					>
						Batal
					</Button>
					<Button variant="destructive" onclick={handleClearActivity} disabled={clearingActivity}>
						{clearingActivity ? 'Menghapus...' : 'Ya, Bersihkan'}
					</Button>
				</Card.Footer>
			</Card.Root>
		</div>
	</div>
{/if}
