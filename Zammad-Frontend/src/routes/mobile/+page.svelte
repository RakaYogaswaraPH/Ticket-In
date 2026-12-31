<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { onMount } from 'svelte';
	import { fly, fade } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { api, ApiError } from '#lib/api/client.js';
	import { formatPriorityLabel } from '#lib/utils.js';
	import type { ZammadTicket } from '#lib/types/zammad.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import { Search, RefreshCw, ChevronRight, AlertCircle, X, Inbox } from '@lucide/svelte';

	let tickets = $state<ZammadTicket[]>([]);
	let loading = $state(true);
	let refreshing = $state(false);
	let errorMessage = $state<string | null>(null);
	let query = $state('');
	let filter = $state<'all' | 'open' | 'closed'>('all');

	const counts = $derived.by(() => {
		let open = 0;
		let closed = 0;
		for (const t of tickets) {
			if (String(t.state ?? '').toLowerCase() === 'closed') closed += 1;
			else open += 1;
		}
		return { all: tickets.length, open, closed };
	});

	const filtered = $derived.by(() => {
		const q = query.trim().toLowerCase();
		return tickets.filter((t) => {
			const state = String(t.state ?? '').toLowerCase();
			if (filter === 'open' && state === 'closed') return false;
			if (filter === 'closed' && state !== 'closed') return false;
			if (!q) return true;
			return (
				String(t.title ?? '')
					.toLowerCase()
					.includes(q) ||
				String(t.number ?? '')
					.toLowerCase()
					.includes(q) ||
				String(t.customer ?? '')
					.toLowerCase()
					.includes(q)
			);
		});
	});

	async function loadTickets(isRefresh = false) {
		if (isRefresh) {
			refreshing = true;
		} else {
			loading = true;
		}
		errorMessage = null;
		try {
			const res = await api.get<ZammadTicket[]>(
				'/api/v1/tickets?expand=true&sort_by=updated_at&order_by=desc&per_page=50'
			);
			tickets = Array.isArray(res) ? res : [];
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat daftar tiket.';
		} finally {
			loading = false;
			refreshing = false;
		}
	}

	function stateMeta(state?: string) {
		const s = (state ?? '').toLowerCase();
		if (s === 'new') {
			return {
				label: 'Baru',
				dot: 'bg-primary',
				text: 'text-primary',
				rail: 'bg-primary'
			};
		}
		if (s === 'open') {
			return {
				label: 'Aktif',
				dot: 'bg-sky-500',
				text: 'text-sky-600 dark:text-sky-400',
				rail: 'bg-sky-500'
			};
		}
		if (s.includes('pending')) {
			return {
				label: 'Tertunda',
				dot: 'bg-amber-500',
				text: 'text-amber-600 dark:text-amber-400',
				rail: 'bg-amber-500'
			};
		}
		if (s === 'closed') {
			return {
				label: 'Selesai',
				dot: 'bg-emerald-500',
				text: 'text-emerald-600 dark:text-emerald-400',
				rail: 'bg-emerald-500/80'
			};
		}
		return {
			label: state || 'Baru',
			dot: 'bg-muted-foreground',
			text: 'text-muted-foreground',
			rail: 'bg-border'
		};
	}

	function relativeTime(iso?: string): string {
		if (!iso) return '';
		const d = new Date(iso);
		if (Number.isNaN(d.getTime())) return '';
		const diffMin = Math.floor((Date.now() - d.getTime()) / 60000);
		if (diffMin < 1) return 'Baru saja';
		if (diffMin < 60) return `${diffMin}m`;
		const diffHour = Math.floor(diffMin / 60);
		if (diffHour < 24) return `${diffHour}j`;
		const diffDay = Math.floor(diffHour / 24);
		if (diffDay < 7) return `${diffDay}h`;
		return d.toLocaleDateString('id-ID', { day: 'numeric', month: 'short' });
	}

	function customerInitials(name?: string): string {
		const clean = (name || 'Pelanggan').trim();
		const parts = clean.split(/\s+/);
		if (parts.length >= 2) return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
		return clean.slice(0, 2).toUpperCase();
	}

	onMount(() => {
		void loadTickets(false);
	});
</script>

<svelte:head>
	<title>Tiket Mobile — {branding.config.app_name}</title>
</svelte:head>

<div class="mx-auto max-w-md space-y-4">
	<!-- Editorial Header -->
	<div class="flex items-end justify-between gap-3 pt-0.5">
		<div class="min-w-0">
			<h1 class="text-[26px] leading-tight font-bold tracking-tight text-foreground">
				Tiket
			</h1>
			<p class="mt-0.5 text-xs font-medium text-muted-foreground">
				{#if loading}
					Menyinkronkan antrean...
				{:else if counts.open > 0}
					{counts.open} aktif · {counts.closed} selesai
				{:else if counts.all > 0}
					Semua {counts.all} tiket sudah selesai
				{:else}
					Belum ada tiket masuk
				{/if}
			</p>
		</div>

		<button
			type="button"
			onclick={() => loadTickets(true)}
			disabled={loading || refreshing}
			aria-label="Muat ulang tiket"
			class="flex min-h-11 min-w-11 shrink-0 items-center justify-center rounded-full border border-border/70 bg-card text-foreground shadow-2xs transition-all hover:bg-muted active:scale-95 disabled:opacity-60"
		>
			<RefreshCw class="size-4 {loading || refreshing ? 'animate-spin text-primary' : ''}" />
		</button>
	</div>

	<!-- Recessed Search Field -->
	<div
		class="relative flex items-center rounded-2xl border border-transparent bg-muted/70 transition-all focus-within:border-primary/35 focus-within:bg-card focus-within:shadow-xs focus-within:ring-2 focus-within:ring-primary/10 dark:bg-card/80"
	>
		<Search class="pointer-events-none ml-3.5 size-4 shrink-0 text-muted-foreground" />
		<input
			type="search"
			bind:value={query}
			placeholder="Cari nomor, judul, atau pelapor..."
			class="h-11 w-full bg-transparent px-2.5 text-sm text-foreground placeholder:text-muted-foreground/80 focus:outline-none"
		/>
		{#if query}
			<button
				type="button"
				onclick={() => (query = '')}
				aria-label="Bersihkan pencarian"
				transition:fade={{ duration: 120 }}
				class="flex min-h-11 min-w-11 shrink-0 items-center justify-center text-muted-foreground hover:text-foreground"
			>
				<X class="size-4" />
			</button>
		{/if}
	</div>

	<!-- Segmented Filter Track -->
	<div class="grid grid-cols-3 gap-1 rounded-2xl bg-muted/75 p-1 dark:bg-card/65">
		{#each [
			{ id: 'all', label: 'Semua', count: counts.all },
			{ id: 'open', label: 'Aktif', count: counts.open },
			{ id: 'closed', label: 'Selesai', count: counts.closed }
		] as tab (tab.id)}
			{@const active = filter === tab.id}
			<button
				type="button"
				onclick={() => (filter = tab.id as 'all' | 'open' | 'closed')}
				class="flex min-h-11 items-center justify-center gap-1.5 rounded-xl px-2 text-xs font-semibold transition-all duration-200 active:scale-[0.98] {active
					? 'bg-card text-foreground shadow-xs ring-1 ring-border/50'
					: 'text-muted-foreground hover:text-foreground'}"
			>
				<span>{tab.label}</span>
				{#if !loading}
					<span
						class="rounded-full px-1.5 py-0.5 text-[10px] font-semibold tabular-nums {active
							? 'bg-primary/12 text-primary'
							: 'bg-background/60 text-muted-foreground'}"
					>
						{tab.count}
					</span>
				{/if}
			</button>
		{/each}
	</div>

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

	<!-- Ticket Feed -->
	{#if loading}
		<div class="space-y-2.5 pt-0.5">
			{#each [1, 2, 3, 4] as item (item)}
				<div class="space-y-2.5 rounded-2xl border border-border/60 bg-card p-4">
					<div class="flex items-center justify-between">
						<Skeleton class="h-3.5 w-24" />
						<Skeleton class="h-3 w-10" />
					</div>
					<Skeleton class="h-4 w-4/5" />
					<div class="flex items-center gap-2 pt-0.5">
						<Skeleton class="size-5 rounded-full" />
						<Skeleton class="h-3 w-24" />
					</div>
				</div>
			{/each}
		</div>
	{:else if filtered.length === 0}
		{@const hasFilterOrSearch = filter !== 'all' || Boolean(query.trim())}
		<div
			in:fade={{ duration: 200 }}
			class="flex flex-col items-center justify-center gap-2 rounded-2xl border border-dashed border-border/80 bg-card/60 px-6 py-14 text-center"
		>
			<div class="flex size-11 items-center justify-center rounded-2xl bg-muted text-muted-foreground">
				<Inbox class="size-5" />
			</div>
			{#if hasFilterOrSearch}
				<p class="text-sm font-semibold text-foreground">
					{i18n.locale === 'id' ? 'Tidak ada tiket ditemukan' : 'No tickets found'}
				</p>
				<p class="max-w-[230px] text-xs text-muted-foreground">
					{i18n.locale === 'id'
						? 'Coba ubah filter status atau kata kunci pencarian.'
						: 'Try adjusting the status filter or search keywords.'}
				</p>
			{:else}
				<p class="text-sm font-semibold text-foreground">
					{i18n.locale === 'id' ? 'Belum ada tiket' : 'No tickets yet'}
				</p>
				<p class="max-w-[230px] text-xs text-muted-foreground">
					{i18n.locale === 'id'
						? 'Tiket masuk akan langsung muncul di sini.'
						: 'Incoming tickets will appear here automatically.'}
				</p>
			{/if}
		</div>
	{:else}
		<div class="space-y-2.5 pt-0.5">
			{#each filtered as ticket, idx (ticket.id)}
				{@const meta = stateMeta(ticket.state)}
				{@const prioLabel = ticket.priority ? formatPriorityLabel(ticket.priority) : ''}
				{@const relTime = relativeTime(ticket.updated_at || ticket.created_at)}
				<a
					href="/mobile/tickets/{ticket.id}"
					in:fly={{ y: 10, duration: 260, delay: Math.min(idx * 35, 220), easing: cubicOut }}
					class="group relative flex overflow-hidden rounded-2xl border border-border/70 bg-card shadow-[0_1px_2px_rgba(0,0,0,0.03)] transition-all duration-200 hover:border-primary/30 active:scale-[0.985] active:bg-muted/30"
				>
					<!-- Subtle Status Rail -->
					<span
						class="w-1 shrink-0 {meta.rail}"
						aria-hidden="true"
					></span>

					<div class="flex min-w-0 flex-1 items-center gap-3 py-3.5 pr-3.5 pl-3">
						<div class="min-w-0 flex-1 space-y-2">
							<!-- Top Meta Row -->
							<div class="flex items-center justify-between gap-2">
								<div class="flex min-w-0 items-center gap-1.5 text-[11px]">
									<span class="font-mono font-semibold text-muted-foreground tabular-nums">
										#{ticket.number}
									</span>
									<span class="text-border">·</span>
									<span class="inline-flex items-center gap-1 font-semibold {meta.text}">
										<span class="size-1.5 rounded-full {meta.dot}"></span>
										{meta.label}
									</span>
								</div>

								{#if relTime}
									<span class="shrink-0 text-[11px] font-medium text-muted-foreground/85 tabular-nums">
										{relTime}
									</span>
								{/if}
							</div>

							<!-- Title -->
							<p class="line-clamp-2 text-[14.5px] leading-snug font-semibold text-foreground">
								{ticket.title}
							</p>

							<!-- Reporter Footer -->
							<div class="flex items-center justify-between gap-2 pt-0.5">
								<div class="flex min-w-0 items-center gap-2">
									<span
										class="flex size-5 shrink-0 items-center justify-center rounded-full bg-muted text-[9px] font-bold text-foreground/75"
									>
										{customerInitials(ticket.customer)}
									</span>
									<span class="truncate text-xs text-muted-foreground">
										{ticket.customer || 'Pelanggan'}
									</span>
								</div>
								{#if prioLabel}
									<span class="shrink-0 text-[11px] text-muted-foreground/80">
										{prioLabel}
									</span>
								{/if}
							</div>
						</div>

						<ChevronRight class="size-4 shrink-0 text-muted-foreground/60 transition-transform duration-200 group-hover:translate-x-0.5 group-hover:text-primary" />
					</div>
				</a>
			{/each}
		</div>
	{/if}
</div>
