<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { onMount } from 'svelte';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { formatPriorityLabel, formatStateLabel } from '#lib/utils.js';
	import type { ZammadTicket } from '#lib/types/zammad.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import { Plus, Search, RefreshCw, AlertCircle, Ticket } from '@lucide/svelte';

	let tickets = $state<ZammadTicket[]>([]);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);
	let searchQuery = $state('');
	let statusFilter = $state<'all' | 'open' | 'new' | 'pending' | 'closed'>('all');
	let pageNum = $state(1);
	const perPage = 20;

	async function loadTickets() {
		loading = true;
		errorMessage = null;
		try {
			const q = searchQuery.trim();
			if (q) {
				const res = await api.get<ZammadTicket[] | { assets?: { Ticket?: Record<string, ZammadTicket> } }>(
					`/api/v1/tickets/search?query=${encodeURIComponent(q)}&expand=true&limit=50`
				);
				if (Array.isArray(res)) {
					tickets = res;
				} else if (res?.assets?.Ticket) {
					tickets = Object.values(res.assets.Ticket);
				} else {
					tickets = [];
				}
			} else {
				const res = await api.get<ZammadTicket[]>(
					`/api/v1/tickets?expand=true&page=${pageNum}&per_page=${perPage}`
				);
				tickets = Array.isArray(res) ? res : [];
			}
		} catch (err) {
			errorMessage =
				err instanceof ApiError
					? err.message
					: i18n.locale === 'id'
						? 'Gagal memuat daftar tiket.'
						: 'Failed to load tickets.';
			tickets = [];
		} finally {
			loading = false;
		}
	}

	const filteredTickets = $derived.by(() => {
		const list =
			statusFilter === 'all'
				? tickets
				: tickets.filter((t) => {
						const st = (t.state ?? '').toLowerCase();
						if (statusFilter === 'pending') return st.includes('pending');
						return st === statusFilter;
					});

		return [...list].sort(
			(a, b) => new Date(b.updated_at).getTime() - new Date(a.updated_at).getTime()
		);
	});

	function stateBadgeVariant(state?: string): 'default' | 'secondary' | 'destructive' | 'outline' {
		const st = (state ?? '').toLowerCase();
		if (st === 'closed') return 'secondary';
		if (st === 'new') return 'default';
		if (st.includes('pending')) return 'outline';
		return 'default';
	}

	function resolveTicketAgent(t: ZammadTicket): string {
		const rawOwner = (t.handled_by || t.owner || '').trim();
		if (rawOwner && rawOwner !== '-') return rawOwner;
		const updater = (t.updated_by || '').trim();
		if (updater && updater !== '-' && updater !== t.customer) return updater;
		return i18n.locale === 'id' ? 'Belum ditugaskan' : 'Unassigned';
	}

	function formatDate(iso: string): string {
		const d = new Date(iso);
		if (Number.isNaN(d.getTime())) return iso;
		return d.toLocaleString(i18n.locale === 'id' ? 'id-ID' : 'en-US', {
			day: '2-digit',
			month: 'short',
			year: 'numeric',
			hour: '2-digit',
			minute: '2-digit'
		});
	}

	onMount(() => {
		void loadTickets();
		const handleTicketUpdated = () => {
			void loadTickets();
		};
		window.addEventListener('brisk:ticket-updated', handleTicketUpdated);
		return () => window.removeEventListener('brisk:ticket-updated', handleTicketUpdated);
	});
</script>

<svelte:head>
	<title>{i18n.locale === 'id' ? 'Daftar Tiket' : 'Tickets'} — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-6">
	<div class="flex flex-col gap-3 @lg:flex-row @lg:items-center @lg:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-2xl font-bold tracking-tight">{i18n.locale === 'id' ? 'Daftar Tiket' : 'Tickets'}</h2>
			<p class="text-sm text-muted-foreground">
				{i18n.locale === 'id'
					? 'Kelola dan pantau tiket layanan IT Helpdesk.'
					: 'Manage and monitor IT Helpdesk support tickets.'}
			</p>
		</div>
		<div class="flex shrink-0 flex-wrap items-center gap-2">
			<Button variant="outline" size="sm" onclick={loadTickets} disabled={loading}>
				<RefreshCw class="mr-2 size-3.5 {loading ? 'animate-spin' : ''}" />
				{i18n.locale === 'id' ? 'Refresh' : 'Refresh'}
			</Button>
			{#if !auth.isAgent}
				<Button href="/tickets/new" size="sm">
					<Plus class="mr-2 size-4" />
					{i18n.locale === 'id' ? 'Buat Tiket' : 'New Ticket'}
				</Button>
			{/if}
		</div>
	</div>

	{#if errorMessage}
		<div
			role="alert"
			class="flex items-center gap-2 rounded-md border border-destructive/30 bg-destructive/10 p-3 text-sm text-destructive"
		>
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	<!-- Unified Filter + Searchbar + Ticket Table Card -->
	<Card.Root class="gap-0 py-4">
		<Card.Header class="flex flex-col gap-3 border-b pb-3.5 @3xl:flex-row @3xl:items-center @3xl:justify-between">
			<div class="flex flex-wrap gap-1.5">
				{#each [
					{ key: 'all', label: i18n.locale === 'id' ? 'Semua' : 'All' },
					{ key: 'new', label: formatStateLabel('new') },
					{ key: 'open', label: formatStateLabel('open') },
					{ key: 'pending', label: formatStateLabel('pending') },
					{ key: 'closed', label: formatStateLabel('closed') }
				] as tab (tab.key)}
					<Button
						size="sm"
						variant={statusFilter === tab.key ? 'default' : 'outline'}
						onclick={() => (statusFilter = tab.key as typeof statusFilter)}
					>
						{tab.label}
					</Button>
				{/each}
			</div>

			<form
				onsubmit={(e) => {
					e.preventDefault();
					pageNum = 1;
					void loadTickets();
				}}
				class="flex w-full shrink-0 gap-2 @3xl:w-76"
			>
				<Input
					type="text"
					bind:value={searchQuery}
					placeholder={i18n.locale === 'id' ? 'Cari nomor atau judul tiket...' : 'Search ticket number or title...'}
				/>
				<Button type="submit" variant="secondary" size="icon" aria-label={i18n.locale === 'id' ? 'Cari' : 'Search'}>
					<Search class="size-4" />
				</Button>
			</form>
		</Card.Header>

		<Card.Content class="pt-3">
			{#if loading}
				<div class="space-y-3 py-2">
					{#each [1, 2, 3, 4, 5] as row (row)}
						<div class="flex items-center justify-between gap-4 border-b pb-3 last:border-b-0 last:pb-0">
							<div class="flex-1 space-y-1.5">
								<Skeleton class="h-4 w-20" />
								<Skeleton class="h-3.5 w-64" />
							</div>
							<Skeleton class="h-6 w-16 rounded-full" />
							<Skeleton class="hidden h-4 w-20 sm:block" />
							<Skeleton class="hidden h-4 w-24 md:block" />
							<Skeleton class="h-4 w-28" />
						</div>
					{/each}
				</div>
			{:else if filteredTickets.length === 0}
				{@const hasFilterOrSearch = statusFilter !== 'all' || Boolean(searchQuery.trim())}
				<div class="animate-brisk-fade-up flex flex-col items-center justify-center gap-2 py-12 text-center">
					<Ticket class="size-8 text-muted-foreground" />
					{#if hasFilterOrSearch}
						<p class="text-sm font-medium">{i18n.locale === 'id' ? 'Tidak ada tiket ditemukan' : 'No tickets found'}</p>
						<p class="text-xs text-muted-foreground">
							{i18n.locale === 'id'
								? 'Coba ubah filter status atau kata kunci pencarian.'
								: 'Try adjusting the status filter or search keywords.'}
						</p>
					{:else}
						<p class="text-sm font-medium">{i18n.locale === 'id' ? 'Belum ada tiket' : 'No tickets yet'}</p>
						<p class="text-xs text-muted-foreground">
							{i18n.locale === 'id'
								? 'Tiket masuk akan langsung muncul di sini.'
								: 'Incoming tickets will appear here automatically.'}
						</p>
					{/if}
				</div>
			{:else}
				<div class="animate-brisk-fade-up overflow-x-auto">
					<table class="w-full min-w-[680px] text-left text-sm">
						<thead class="border-b text-xs whitespace-nowrap text-muted-foreground uppercase">
							<tr>
								<th class="w-12 py-2 pr-3">{i18n.locale === 'id' ? 'No.' : 'No.'}</th>
								<th class="min-w-[200px] py-2 pr-4">{i18n.locale === 'id' ? 'Tiket' : 'Ticket'}</th>
								<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Status' : 'Status'}</th>
								<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Prioritas' : 'Priority'}</th>
								<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Group' : 'Group'}</th>
								<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Customer' : 'Customer'}</th>
								<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Agent' : 'Agent'}</th>
								<th class="py-2 text-right">{i18n.locale === 'id' ? 'Diperbarui' : 'Updated'}</th>
							</tr>
						</thead>
						<tbody class="divide-y">
							{#each filteredTickets as t, idx (t.id)}
								<tr class="hover:bg-muted/40">
									<td class="py-3 pr-3 font-mono text-xs whitespace-nowrap text-muted-foreground">{idx + 1}</td>
									<td class="py-3 pr-4">
										<a href="/tickets/{t.id}" class="block no-underline transition-colors hover:text-primary">
											<span class="font-semibold text-primary">#{t.number}</span>
											<span class="block max-w-xs truncate text-foreground">{t.title}</span>
										</a>
									</td>
									<td class="py-3 pr-4 whitespace-nowrap">
										<Badge variant={stateBadgeVariant(t.state)}>
											{formatStateLabel(t.state ?? 'open')}
										</Badge>
									</td>
									<td class="py-3 pr-4 text-xs whitespace-nowrap">{formatPriorityLabel(t.priority)}</td>
									<td class="py-3 pr-4 text-xs whitespace-nowrap">{t.group ?? '-'}</td>
									<td class="max-w-[140px] truncate py-3 pr-4 text-xs">{t.customer ?? '-'}</td>
									<td
										class="max-w-[160px] truncate py-3 pr-4 text-xs font-medium text-foreground"
										title={resolveTicketAgent(t)}
									>
										{resolveTicketAgent(t)}
									</td>
									<td class="py-3 text-right text-xs whitespace-nowrap text-muted-foreground">
										{formatDate(t.updated_at)}
									</td>
								</tr>
							{/each}
						</tbody>
					</table>
				</div>

				{#if !searchQuery.trim()}
					<div class="mt-4 flex items-center justify-between border-t pt-4 text-sm">
						<span class="text-muted-foreground">{i18n.locale === 'id' ? 'Halaman' : 'Page'} {pageNum}</span>
						<div class="flex gap-2">
							<Button
								variant="outline"
								size="sm"
								disabled={pageNum <= 1 || loading}
								onclick={() => {
									pageNum -= 1;
									void loadTickets();
								}}
							>
								{i18n.locale === 'id' ? 'Sebelumnya' : 'Previous'}
							</Button>
							<Button
								variant="outline"
								size="sm"
								disabled={tickets.length < perPage || loading}
								onclick={() => {
									pageNum += 1;
									void loadTickets();
								}}
							>
								{i18n.locale === 'id' ? 'Berikutnya' : 'Next'}
							</Button>
						</div>
					</div>
				{/if}
			{/if}
		</Card.Content>
	</Card.Root>
</div>
