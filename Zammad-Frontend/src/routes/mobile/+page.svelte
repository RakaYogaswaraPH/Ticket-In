<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { api, ApiError } from '#lib/api/client.js';
	import { formatPriorityLabel } from '#lib/utils.js';
	import type { ZammadTicket } from '#lib/types/zammad.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import { Search, RefreshCw, ChevronRight, AlertCircle } from '@lucide/svelte';

	let tickets = $state<ZammadTicket[]>([]);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);
	let query = $state('');
	let filter = $state<'all' | 'open' | 'closed'>('all');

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
					.includes(q)
			);
		});
	});

	async function loadTickets(silent = false) {
		if (!silent) {
			loading = true;
			errorMessage = null;
		}
		try {
			const res = await api.get<ZammadTicket[]>(
				'/api/v1/tickets?expand=true&sort_by=updated_at&order_by=desc&per_page=50'
			);
			tickets = Array.isArray(res) ? res : [];
		} catch (err) {
			if (!silent) {
				errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat daftar tiket.';
			}
		} finally {
			if (!silent) loading = false;
		}
	}

	function stateColor(state?: string): string {
		const s = (state ?? '').toLowerCase();
		if (s === 'new') return 'bg-primary text-primary-foreground';
		if (s === 'open') return 'bg-blue-600 text-white';
		if (s === 'closed') return 'bg-emerald-600 text-white';
		return 'bg-muted text-foreground';
	}

	onMount(() => {
		void loadTickets();
	});
</script>

<svelte:head>
	<title>Tiket Mobile — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-3">
	<div class="flex items-center justify-between">
		<h1 class="text-lg font-bold tracking-tight">Daftar Tiket</h1>
		<button
			type="button"
			onclick={() => loadTickets(false)}
			class="inline-flex items-center gap-1 rounded-lg border bg-white px-2.5 py-1.5 text-xs font-medium text-foreground shadow-2xs"
		>
			<RefreshCw class="size-3.5 {loading ? 'animate-spin' : ''}" />
			<span>Muat Ulang</span>
		</button>
	</div>

	<div class="relative">
		<Search class="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground" />
		<Input
			bind:value={query}
			placeholder="Cari #nomor atau judul tiket..."
			class="h-10 bg-white pl-9 text-sm"
		/>
	</div>

	<div class="flex gap-1.5">
		{#each [
			{ id: 'all', label: 'Semua' },
			{ id: 'open', label: 'Aktif' },
			{ id: 'closed', label: 'Selesai' }
		] as tab (tab.id)}
			<button
				type="button"
				onclick={() => (filter = tab.id as 'all' | 'open' | 'closed')}
				class="rounded-full px-3 py-1 text-xs font-medium transition-colors {filter === tab.id
					? 'bg-primary text-primary-foreground'
					: 'border bg-white text-muted-foreground'}"
			>
				{tab.label}
			</button>
		{/each}
	</div>

	{#if errorMessage}
		<div class="flex items-center gap-2 rounded-lg border border-destructive/30 bg-destructive/10 p-3 text-xs text-destructive">
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	{#if loading}
		<div class="space-y-2.5">
			{#each [1, 2, 3, 4] as item (item)}
				<div class="rounded-xl border bg-white p-3.5 space-y-2">
					<Skeleton class="h-4 w-24" />
					<Skeleton class="h-4 w-3/4" />
					<Skeleton class="h-3 w-1/2" />
				</div>
			{/each}
		</div>
	{:else if filtered.length === 0}
		<div class="rounded-xl border bg-white py-10 text-center text-xs text-muted-foreground">
			Tidak ada tiket ditemukan.
		</div>
	{:else}
		<div class="space-y-2">
			{#each filtered as ticket (ticket.id)}
				<a
					href="/mobile/tickets/{ticket.id}"
					class="flex items-center justify-between gap-2 rounded-xl border bg-white p-3.5 shadow-2xs transition-colors active:bg-muted/40"
				>
					<div class="min-w-0 flex-1 space-y-1">
						<div class="flex items-center gap-1.5">
							<span class="font-mono text-[11px] font-semibold text-muted-foreground">
								#{ticket.number}
							</span>
							<Badge class="h-4 px-1.5 text-[10px] {stateColor(ticket.state)}">
								{ticket.state ?? 'new'}
							</Badge>
							{#if ticket.priority}
								<span class="text-[10px] text-muted-foreground">
									• {formatPriorityLabel(ticket.priority)}
								</span>
							{/if}
						</div>
						<p class="truncate text-sm font-semibold text-foreground">{ticket.title}</p>
						<p class="truncate text-[11px] text-muted-foreground">
							{ticket.customer || 'Pelanggan'}
						</p>
					</div>
					<ChevronRight class="size-4 shrink-0 text-muted-foreground" />
				</a>
			{/each}
		</div>
	{/if}
</div>
