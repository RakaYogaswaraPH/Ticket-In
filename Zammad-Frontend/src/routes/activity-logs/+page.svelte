<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { onMount } from 'svelte';
	import { fade, fly, scale } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import type { ActivityStreamItem } from '#lib/types/zammad.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import {
		Activity,
		AlertCircle,
		ArrowUpRight,
		CheckCircle2,
		ChevronLeft,
		ChevronRight,
		Clock3,
		Layers,
		LogIn,
		MessageSquareText,
		RefreshCw,
		Search,
		ShieldAlert,
		Ticket,
		TicketCheck,
		TicketPlus,
		Trash2,
		UserCog,
		UserRound,
		X
	} from '@lucide/svelte';

	type CategoryFilter = 'all' | 'ticket' | 'reply' | 'session' | 'system';

	let activities = $state<ActivityStreamItem[]>([]);
	let loading = $state(true);
	let clearing = $state(false);
	let showClearConfirm = $state(false);
	let limit = $state(50);
	let search = $state('');
	let category = $state<CategoryFilter>('all');
	let currentPage = $state(1);
	const PAGE_SIZE = 10;

	let errorMessage = $state<string | null>(null);
	let successMessage = $state<string | null>(null);
	let successTimer: ReturnType<typeof setTimeout> | null = null;

	function showSuccess(msg: string) {
		if (successTimer) clearTimeout(successTimer);
		successMessage = msg;
		successTimer = setTimeout(() => {
			successMessage = null;
			successTimer = null;
		}, 3200);
	}

	function classifyActivity(item: ActivityStreamItem): CategoryFilter {
		const t = (item.type ?? '').toLowerCase();
		const obj = (item.object ?? '').toLowerCase();
		if (t.includes('session')) return 'session';
		if (obj.includes('article') || t.includes('note')) return 'reply';
		if (obj.includes('ticket')) return 'ticket';
		return 'system';
	}

	function activityVisual(item: ActivityStreamItem) {
		const t = (item.type ?? '').toLowerCase();
		const obj = (item.object ?? '').toLowerCase();

		if (t.includes('session')) {
			return {
				icon: LogIn,
				boxClass: 'border-emerald-500/25 bg-emerald-500/10 text-emerald-600 dark:text-emerald-400',
				badgeClass: 'border-emerald-500/25 bg-emerald-500/10 text-emerald-700 dark:text-emerald-300',
				typeLabel: i18n.locale === 'id' ? 'Sesi Masuk' : 'Sign In'
			};
		}
		if (obj.includes('article') || t.includes('note')) {
			return {
				icon: MessageSquareText,
				boxClass: 'border-blue-500/25 bg-blue-500/10 text-blue-600 dark:text-blue-400',
				badgeClass: 'border-blue-500/25 bg-blue-500/10 text-blue-700 dark:text-blue-300',
				typeLabel: i18n.locale === 'id' ? 'Balasan Tiket' : 'Ticket Reply'
			};
		}
		if (obj.includes('ticket') && t === 'create') {
			return {
				icon: TicketPlus,
				boxClass: 'border-primary/25 bg-accent text-primary',
				badgeClass: 'border-primary/25 bg-accent text-accent-foreground',
				typeLabel: i18n.locale === 'id' ? 'Tiket Baru' : 'New Ticket'
			};
		}
		if (obj.includes('ticket')) {
			return {
				icon: TicketCheck,
				boxClass: 'border-border bg-muted/60 text-foreground/80',
				badgeClass: 'border-border bg-muted/60 text-foreground/80',
				typeLabel:
					t === 'update'
						? i18n.locale === 'id'
							? 'Tiket Diperbarui'
							: 'Ticket Updated'
						: item.type || (i18n.locale === 'id' ? 'Tiket' : 'Ticket')
			};
		}
		return {
			icon: UserCog,
			boxClass: 'border-amber-500/25 bg-amber-500/10 text-amber-700 dark:text-amber-400',
			badgeClass: 'border-amber-500/25 bg-amber-500/10 text-amber-800 dark:text-amber-300',
			typeLabel:
				t === 'create'
					? i18n.locale === 'id'
						? 'Data Dibuat'
						: 'Record Created'
					: t === 'update'
						? i18n.locale === 'id'
							? 'Data Diperbarui'
							: 'Record Updated'
						: item.type || (i18n.locale === 'id' ? 'Sistem' : 'System')
		};
	}

	function formatTime(iso?: string): string {
		if (!iso) return '-';
		const d = new Date(iso);
		if (Number.isNaN(d.getTime())) return iso;
		return d.toLocaleString('id-ID', {
			day: '2-digit',
			month: 'short',
			year: 'numeric',
			hour: '2-digit',
			minute: '2-digit'
		});
	}

	const filteredActivities = $derived.by(() => {
		const q = search.trim().toLowerCase();
		return activities.filter((item) => {
			if (category !== 'all' && classifyActivity(item) !== category) return false;
			if (!q) return true;
			const text = [
				item.title,
				item.created_by,
				item.object,
				item.type,
				item.group,
				String(item.o_id ?? '')
			]
				.filter(Boolean)
				.join(' ')
				.toLowerCase();
			return text.includes(q);
		});
	});

	const totalPages = $derived(Math.max(1, Math.ceil(filteredActivities.length / PAGE_SIZE)));
	const safePage = $derived(Math.min(currentPage, totalPages));
	const paginatedActivities = $derived(
		filteredActivities.slice((safePage - 1) * PAGE_SIZE, safePage * PAGE_SIZE)
	);

	async function loadLogs() {
		currentPage = 1;
		loading = true;
		errorMessage = null;
		try {
			const res = await api.get<ActivityStreamItem[]>(
				`/api/v1/activity_stream?limit=${limit}&expand=true`
			);
			activities = Array.isArray(res) ? res : [];
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat log aktivitas.';
		} finally {
			loading = false;
		}
	}

	async function handleClear() {
		if (activities.length === 0) return;
		clearing = true;
		errorMessage = null;
		try {
			await api.post('/api/v1/activity_stream/clear');
			activities = [];
			showClearConfirm = false;
			showSuccess('Seluruh log aktivitas berhasil dibersihkan');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal membersihkan log aktivitas.';
		} finally {
			clearing = false;
		}
	}

	const categoryTabs: Array<{ id: CategoryFilter; label: string; icon: typeof Layers }> = $derived([
		{ id: 'all', label: i18n.locale === 'id' ? 'Semua' : 'All', icon: Layers },
		{ id: 'ticket', label: i18n.locale === 'id' ? 'Tiket' : 'Tickets', icon: Ticket },
		{ id: 'reply', label: i18n.locale === 'id' ? 'Balasan' : 'Replies', icon: MessageSquareText },
		{ id: 'session', label: i18n.locale === 'id' ? 'Sesi Masuk' : 'Sign Ins', icon: LogIn },
		{ id: 'system', label: i18n.locale === 'id' ? 'Sistem & User' : 'System & Users', icon: UserCog }
	]);

	onMount(() => {
		if (auth.isAgent) {
			void loadLogs();
		}
		return () => {
			if (successTimer) clearTimeout(successTimer);
		};
	});
</script>

<svelte:head>
	<title>{i18n.t('nav.activityLogs')} — {branding.config.app_name}</title>
</svelte:head>

{#if successMessage}
	<div
		transition:fly={{ y: 12, duration: 220, easing: cubicOut }}
		role="status"
		class="fixed right-6 bottom-14 z-40 flex items-center gap-2.5 rounded-xl border border-emerald-500/35 bg-emerald-50/95 px-4 py-2.5 text-sm font-medium text-emerald-800 shadow-lg shadow-emerald-950/5 backdrop-blur-md dark:bg-emerald-950/90 dark:text-emerald-200"
	>
		<CheckCircle2 class="size-4 shrink-0 text-emerald-600 dark:text-emerald-400" />
		<span>{successMessage}</span>
		<button
			type="button"
			onclick={() => (successMessage = null)}
			aria-label="Tutup"
			class="ml-1 rounded p-0.5 text-emerald-700/70 hover:bg-emerald-500/15 hover:text-emerald-900 dark:text-emerald-300/70"
		>
			<X class="size-3.5" />
		</button>
	</div>
{/if}

{#if !auth.isAgent}
	<Card.Root class="mx-auto max-w-lg">
		<Card.Header>
			<Card.Title class="flex items-center gap-2 text-destructive">
				<ShieldAlert class="size-5" />
				<span>{i18n.locale === 'id' ? 'Akses Terbatas' : 'Restricted Access'}</span>
			</Card.Title>
			<Card.Description>
				{i18n.locale === 'id'
					? 'Halaman Log Aktivitas hanya tersedia untuk Agent dan Administrator.'
					: 'The Activity Logs page is only available to Agents and Administrators.'}
			</Card.Description>
		</Card.Header>
	</Card.Root>
{:else}
	<div class="space-y-5">
		<!-- Header -->
		<div class="flex flex-col gap-3 @2xl:flex-row @2xl:items-center @2xl:justify-between">
			<div class="min-w-0 flex-1">
				<h2 class="text-2xl font-bold tracking-tight">{i18n.t('nav.activityLogs')}</h2>
				<p class="text-sm text-muted-foreground">
					{i18n.locale === 'id'
						? 'Riwayat lengkap kejadian tiket, balasan, sesi masuk pengguna, dan perubahan sistem.'
						: 'Complete history of ticket events, replies, user sign-ins, and system changes.'}
				</p>
			</div>

			<div class="flex shrink-0 flex-wrap items-center gap-2">
				<select
					bind:value={limit}
					onchange={loadLogs}
					disabled={loading}
					aria-label={i18n.locale === 'id' ? 'Jumlah log' : 'Log limit'}
					class="flex h-9 shrink-0 rounded-lg border border-input bg-card px-3 py-1 text-xs font-medium whitespace-nowrap text-foreground"
				>
					<option value={50}>{i18n.locale === 'id' ? '50 Log Terakhir' : 'Last 50 Logs'}</option>
					<option value={100}>{i18n.locale === 'id' ? '100 Log Terakhir' : 'Last 100 Logs'}</option>
					<option value={200}>{i18n.locale === 'id' ? '200 Log Terakhir' : 'Last 200 Logs'}</option>
				</select>

				<Button
					variant="outline"
					size="sm"
					onclick={loadLogs}
					disabled={loading}
					class="shrink-0 bg-card whitespace-nowrap"
				>
					<RefreshCw class="mr-1.5 size-3.5 {loading ? 'animate-spin' : ''}" />
					{i18n.t('common.refresh')}
				</Button>

				{#if auth.isAdmin}
					<Button
						variant="outline"
						size="sm"
						disabled={activities.length === 0 || clearing}
						onclick={() => (showClearConfirm = true)}
						class="shrink-0 bg-card whitespace-nowrap text-muted-foreground hover:border-destructive/40 hover:text-destructive"
					>
						<Trash2 class="mr-1.5 size-3.5" />
						{i18n.locale === 'id' ? 'Bersihkan Log' : 'Clear Logs'}
					</Button>
				{/if}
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

		<!-- Filter & Search Bar -->
		<div class="flex flex-col gap-3 rounded-2xl border bg-card p-4 @3xl:flex-row @3xl:items-center @3xl:justify-between">
			<div class="flex flex-wrap gap-1.5">
				{#each categoryTabs as tab (tab.id)}
					{@const TabIcon = tab.icon}
					<button
						type="button"
						onclick={() => {
							category = tab.id;
							currentPage = 1;
						}}
						class="inline-flex shrink-0 items-center gap-1.5 rounded-lg border px-3 py-1.5 text-xs font-medium whitespace-nowrap transition-colors {category ===
						tab.id
							? 'border-primary bg-primary text-primary-foreground'
							: 'bg-background text-muted-foreground hover:bg-muted hover:text-foreground'}"
					>
						<TabIcon class="size-3.5" />
						<span>{tab.label}</span>
					</button>
				{/each}
			</div>

			<div class="relative w-full shrink-0 @3xl:w-64">
				<Search
					class="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground"
				/>
				<Input
					bind:value={search}
					oninput={() => (currentPage = 1)}
					placeholder={i18n.locale === 'id' ? 'Cari pengguna, tiket, grup...' : 'Search user, ticket, group...'}
					class="h-9 bg-background/60 pl-9 text-xs"
				/>
			</div>
		</div>

		<!-- Activity Log List -->
		<section class="rounded-2xl border bg-card p-5">
			{#if loading}
				<div class="space-y-3">
					{#each [1, 2, 3, 4, 5, 6] as row (row)}
						<div class="flex items-center gap-3.5 py-2">
							<Skeleton class="size-9 rounded-xl" />
							<div class="flex-1 space-y-1.5">
								<Skeleton class="h-4 w-64" />
								<Skeleton class="h-3 w-44" />
							</div>
							<Skeleton class="h-3 w-28" />
						</div>
					{/each}
				</div>
			{:else if filteredActivities.length === 0}
				<div class="flex flex-col items-center justify-center gap-2 py-14 text-center">
					<Activity class="size-9 text-muted-foreground/45" />
					<p class="text-sm font-medium text-foreground">
						{activities.length === 0
							? i18n.locale === 'id'
								? 'Belum ada log aktivitas'
								: 'No activity logs yet'
							: i18n.locale === 'id'
								? 'Tidak ada log yang cocok'
								: 'No matching logs'}
					</p>
					<p class="text-xs text-muted-foreground">
						{activities.length === 0
							? i18n.locale === 'id'
								? 'Aktivitas tiket, balasan, dan sesi login akan tercatat otomatis di sini.'
								: 'Ticket events, replies, and login sessions will be recorded here automatically.'
							: i18n.locale === 'id'
								? 'Coba ubah filter kategori atau kata kunci pencarian.'
								: 'Try adjusting the category filter or search keywords.'}
					</p>
				</div>
			{:else}
				<div class="mb-3 flex flex-wrap items-center justify-between gap-2 border-b pb-2.5 text-xs text-muted-foreground">
					<span>
						{#if i18n.locale === 'id'}
							Menampilkan <strong>{(safePage - 1) * PAGE_SIZE + 1}–{Math.min(safePage * PAGE_SIZE, filteredActivities.length)}</strong>
							dari <strong>{filteredActivities.length}</strong> catatan aktivitas
						{:else}
							Showing <strong>{(safePage - 1) * PAGE_SIZE + 1}–{Math.min(safePage * PAGE_SIZE, filteredActivities.length)}</strong>
							of <strong>{filteredActivities.length}</strong> activity logs
						{/if}
					</span>
					{#if totalPages > 1}
						<span>{i18n.locale === 'id' ? `Halaman ${safePage} dari ${totalPages}` : `Page ${safePage} of ${totalPages}`}</span>
					{/if}
				</div>

				<div class="divide-y">
					{#each paginatedActivities as item (item.id)}
						{@const av = activityVisual(item)}
						{@const ActIcon = av.icon}
						{@const isTicketObject = (item.object ?? '').toLowerCase() === 'ticket' && item.o_id}
						<div class="flex flex-col gap-2 py-3 first:pt-1 last:pb-1 sm:flex-row sm:items-center sm:justify-between">
							<div class="flex min-w-0 items-start gap-3.5">
								<div
									class="mt-0.5 flex size-9 shrink-0 items-center justify-center rounded-xl border {av.boxClass}"
								>
									<ActIcon class="size-4" />
								</div>

								<div class="min-w-0 space-y-1">
									<div class="flex flex-wrap items-center gap-2">
										{#if isTicketObject}
											<a
												href="/tickets/{item.o_id}"
												class="inline-flex items-center gap-1 truncate text-sm font-semibold text-foreground hover:text-primary"
											>
												<span class="truncate">
													{item.title ?? `${i18n.locale === 'id' ? 'Tiket' : 'Ticket'} #${item.o_id}`}
												</span>
												<ArrowUpRight class="size-3.5 shrink-0 text-muted-foreground" />
											</a>
										{:else}
											<p class="truncate text-sm font-semibold text-foreground">
												{item.title ?? `${item.object ?? 'Item'} #${item.o_id}`}
											</p>
										{/if}

										<span class="rounded-md border px-2 py-0.5 text-[10px] font-semibold {av.badgeClass}">
											{av.typeLabel}
										</span>
									</div>

									<div class="flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-muted-foreground">
										<span class="inline-flex items-center gap-1">
											<UserRound class="size-3" />
											{item.created_by ?? (i18n.locale === 'id' ? 'Sistem' : 'System')}
										</span>
										{#if item.group}
											<span class="inline-flex items-center gap-1">
												<Layers class="size-3" />
												{item.group}
											</span>
										{/if}
									</div>
								</div>
							</div>

							<div class="flex shrink-0 items-center gap-1.5 pl-12 text-xs text-muted-foreground sm:pl-0">
								<Clock3 class="size-3.5 text-muted-foreground/70" />
								<span>{formatTime(item.created_at)}</span>
							</div>
						</div>
					{/each}
				</div>

				{#if totalPages > 1}
					<div class="mt-4 flex items-center justify-between border-t pt-3.5">
						<Button
							variant="outline"
							size="sm"
							disabled={safePage <= 1}
							onclick={() => (currentPage = Math.max(1, safePage - 1))}
							class="h-8 text-xs"
						>
							<ChevronLeft class="mr-1 size-3.5" />
							{i18n.locale === 'id' ? 'Sebelumnya' : 'Previous'}
						</Button>

						<span class="text-xs font-medium text-muted-foreground">
							{safePage} / {totalPages}
						</span>

						<Button
							variant="outline"
							size="sm"
							disabled={safePage >= totalPages}
							onclick={() => (currentPage = Math.min(totalPages, safePage + 1))}
							class="h-8 text-xs"
						>
							{i18n.locale === 'id' ? 'Berikutnya' : 'Next'}
							<ChevronRight class="ml-1 size-3.5" />
						</Button>
					</div>
				{/if}
			{/if}
		</section>
	</div>
{/if}

{#if showClearConfirm && auth.isAdmin}
	<div
		transition:fade={{ duration: 180 }}
		class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-[2px]"
	>
		<div transition:scale={{ start: 0.95, duration: 200, easing: cubicOut }} class="w-full max-w-md">
			<Card.Root class="w-full shadow-xl">
				<Card.Header>
					<Card.Title>{i18n.locale === 'id' ? 'Bersihkan Seluruh Log Aktivitas?' : 'Clear All Activity Logs?'}</Card.Title>
					<Card.Description>
						{i18n.locale === 'id'
							? 'Seluruh catatan di Activity Stream akan dihapus permanen dari database.'
							: 'All records in the Activity Stream will be permanently deleted from the database.'}
					</Card.Description>
				</Card.Header>
				<Card.Footer class="flex justify-end gap-2">
					<Button variant="outline" onclick={() => (showClearConfirm = false)} disabled={clearing}>
						{i18n.locale === 'id' ? 'Batal' : 'Cancel'}
					</Button>
					<Button variant="destructive" onclick={handleClear} disabled={clearing}>
						{clearing
							? i18n.locale === 'id'
								? 'Menghapus...'
								: 'Clearing...'
							: i18n.locale === 'id'
								? 'Ya, Bersihkan'
								: 'Yes, Clear'}
					</Button>
				</Card.Footer>
			</Card.Root>
		</div>
	</div>
{/if}
