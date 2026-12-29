<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import type {
		SlaChartData,
		SlaFiltersMeta,
		SlaSummary,
		SlaTicketsResponse
	} from '#lib/types/zammad.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import { Download, Search, RotateCcw, AlertCircle, ShieldAlert } from '@lucide/svelte';

	let fromDate = $state('');
	let toDate = $state('');
	let groupId = $state('');
	let priorityId = $state('');
	let query = $state('');
	let currentPage = $state(1);

	let meta = $state<SlaFiltersMeta>({ groups: [], priorities: [] });
	let summary = $state<SlaSummary | null>(null);
	let chartData = $state<SlaChartData | null>(null);
	let ticketsRes = $state<SlaTicketsResponse | null>(null);

	let loading = $state(false);
	let errorMessage = $state<string | null>(null);

	function buildParams(includePagination = false): string {
		const sp = new URLSearchParams();
		if (fromDate) sp.set('from', fromDate);
		if (toDate) sp.set('to', toDate);
		if (groupId) sp.set('group_id', groupId);
		if (priorityId) sp.set('priority_id', priorityId);
		if (includePagination) {
			if (query.trim()) sp.set('query', query.trim());
			sp.set('page', String(currentPage));
		}
		const str = sp.toString();
		return str ? `?${str}` : '';
	}

	async function loadMeta() {
		try {
			meta = await api.get<SlaFiltersMeta>('/api/v1/sla_reports/filters_meta');
		} catch {
			// Ignore meta error; filters stay empty
		}
	}

	async function loadReports(resetPage = false) {
		if (!auth.isAgent) return;
		if (resetPage) currentPage = 1;

		loading = true;
		errorMessage = null;
		try {
			const baseQs = buildParams(false);
			const ticketQs = buildParams(true);
			const [s, c, t] = await Promise.all([
				api.get<SlaSummary>(`/api/v1/sla_reports/summary${baseQs}`),
				api.get<SlaChartData>(`/api/v1/sla_reports/chart_data${baseQs}`),
				api.get<SlaTicketsResponse>(`/api/v1/sla_reports/tickets${ticketQs}`)
			]);
			summary = s;
			chartData = c;
			ticketsRes = t;
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat laporan Pelayanan.';
		} finally {
			loading = false;
		}
	}

	async function loadTicketsPage(nextPage: number) {
		currentPage = nextPage;
		loading = true;
		try {
			ticketsRes = await api.get<SlaTicketsResponse>(
				`/api/v1/sla_reports/tickets${buildParams(true)}`
			);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat halaman tiket.';
		} finally {
			loading = false;
		}
	}

	function resetFilters() {
		fromDate = '';
		toDate = '';
		groupId = '';
		priorityId = '';
		query = '';
		void loadReports(true);
	}

	function exportCsv() {
		if (!ticketsRes || ticketsRes.tickets.length === 0) return;

		const headers = [
			'No Tiket',
			'Judul',
			'Customer',
			'Agent',
			'Group',
			'Prioritas',
			'Dibuat',
			'Selesai',
			'Durasi (Menit)',
			'Durasi'
		];
		const rows = ticketsRes.tickets.map((t) => [
			t.number,
			`"${t.title.replaceAll('"', '""')}"`,
			`"${t.customer_name.replaceAll('"', '""')}"`,
			`"${t.owner_name.replaceAll('"', '""')}"`,
			`"${t.group_name.replaceAll('"', '""')}"`,
			t.priority_name,
			`"${t.created_at}"`,
			`"${t.close_at}"`,
			t.duration_min,
			`"${t.duration_human}"`
		]);

		const csvContent = [headers.join(','), ...rows.map((r) => r.join(','))].join('\n');
		const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' });
		const url = URL.createObjectURL(blob);
		const link = document.createElement('a');
		link.href = url;
		link.download = `laporan-sla-${new Date().toISOString().slice(0, 10)}.csv`;
		link.click();
		URL.revokeObjectURL(url);
	}

	const maxDistCount = $derived.by(() => {
		if (!chartData) return 1;
		const vals = chartData.distribution_items
			? chartData.distribution_items.map((i) => i.count)
			: Object.values(chartData.distribution);
		return Math.max(1, ...vals);
	});

	const distributionItems = $derived.by(() => {
		if (!chartData) return [];
		if (chartData.distribution_items && chartData.distribution_items.length > 0) {
			return chartData.distribution_items;
		}
		return Object.entries(chartData.distribution).map(([label, count]) => ({
			label,
			color: 'primary' as const,
			count
		}));
	});

	function sopBarClass(color?: string): string {
		switch (color) {
			case 'emerald':
				return 'bg-emerald-500';
			case 'teal':
				return 'bg-teal-500';
			case 'blue':
				return 'bg-blue-500';
			case 'amber':
				return 'bg-amber-500';
			case 'orange':
				return 'bg-orange-500';
			case 'rose':
				return 'bg-rose-500';
			default:
				return 'bg-primary';
		}
	}

	const maxDailyMinutes = $derived.by(() => {
		if (!chartData || chartData.daily_trend.avg_minutes.length === 0) return 1;
		return Math.max(1, ...chartData.daily_trend.avg_minutes);
	});

	onMount(() => {
		if (auth.isAgent) {
			void loadMeta();
			void loadReports(true);
		}
	});
</script>

<svelte:head>
	<title>Laporan Pelayanan — {branding.config.app_name}</title>
</svelte:head>

{#if !auth.isAgent}
	<Card.Root class="mx-auto max-w-lg">
		<Card.Header>
			<Card.Title class="flex items-center gap-2 text-destructive">
				<ShieldAlert class="size-5" />
				<span>Akses Terbatas</span>
			</Card.Title>
			<Card.Description>
				Halaman Laporan Pelayanan hanya tersedia untuk Agent dan Administrator.
			</Card.Description>
		</Card.Header>
	</Card.Root>
{:else}
	<div class="space-y-6">
		<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
			<div class="min-w-0 flex-1">
				<h2 class="text-2xl font-bold tracking-tight">Laporan Pelayanan</h2>
				<p class="text-sm text-muted-foreground">
					Analisis waktu tanggap, durasi penyelesaian tiket, dan tren harian (WIB).
				</p>
			</div>
			<Button
				variant="outline"
				size="sm"
				class="shrink-0 self-start @xl:self-center"
				onclick={exportCsv}
				disabled={!ticketsRes || ticketsRes.tickets.length === 0}
			>
				<Download class="mr-2 size-4" />
				Export CSV
			</Button>
		</div>

		<!-- Filter Bar -->
		<Card.Root>
			<Card.Content class="pt-6">
				<form
					onsubmit={(e) => {
						e.preventDefault();
						void loadReports(true);
					}}
					class="grid gap-4 @md:grid-cols-2 @3xl:grid-cols-3 @5xl:grid-cols-6"
				>
					<div class="space-y-1.5">
						<Label for="from">Dari Tanggal</Label>
						<Input id="from" type="date" bind:value={fromDate} />
					</div>
					<div class="space-y-1.5">
						<Label for="to">Sampai Tanggal</Label>
						<Input id="to" type="date" bind:value={toDate} />
					</div>
					<div class="space-y-1.5">
						<Label for="group">Group</Label>
						<select
							id="group"
							bind:value={groupId}
							class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm shadow-xs"
						>
							<option value="">Semua Group</option>
							{#each meta.groups as g (g.id)}
								<option value={String(g.id)}>{g.name}</option>
							{/each}
						</select>
					</div>
					<div class="space-y-1.5">
						<Label for="priority">Prioritas</Label>
						<select
							id="priority"
							bind:value={priorityId}
							class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm shadow-xs"
						>
							<option value="">Semua Prioritas</option>
							{#each meta.priorities as p (p.id)}
								<option value={String(p.id)}>{p.name}</option>
							{/each}
						</select>
					</div>
					<div class="space-y-1.5">
						<Label for="query">Cari Tiket</Label>
						<Input id="query" type="text" bind:value={query} placeholder="Nomor / judul..." />
					</div>
					<div class="flex items-end gap-2">
						<Button type="submit" class="flex-1" disabled={loading}>
							<Search class="mr-1.5 size-4" />
							Filter
						</Button>
						<Button type="button" variant="outline" size="icon" onclick={resetFilters} title="Reset">
							<RotateCcw class="size-4" />
						</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>

		{#if errorMessage}
			<div
				role="alert"
				class="flex items-center gap-2 rounded-md border border-destructive/30 bg-destructive/10 p-3 text-sm text-destructive"
			>
				<AlertCircle class="size-4 shrink-0" />
				<span>{errorMessage}</span>
			</div>
		{/if}

		<!-- Summary KPIs -->
		<div class="grid gap-4 @md:grid-cols-2 @4xl:grid-cols-4">
			{#if loading && !summary}
				{#each [1, 2, 3, 4] as kpi (kpi)}
					<Card.Root class="flex h-full flex-col justify-between">
						<Card.Header class="space-y-2 pb-2">
							<Skeleton class="h-4 w-28" />
							<Skeleton class="h-7 w-20" />
						</Card.Header>
						<Card.Content class="pt-0"><Skeleton class="h-3 w-36" /></Card.Content>
					</Card.Root>
				{/each}
			{:else}
			<Card.Root class="flex h-full flex-col justify-between">
				<Card.Header class="pb-2">
					<Card.Description>Total Tiket Selesai</Card.Description>
					<Card.Title class="text-2xl font-bold tracking-tight tabular-nums">
						{summary ? summary.total_closed.toLocaleString('id-ID') : '—'}
					</Card.Title>
				</Card.Header>
				<Card.Content class="pt-0 text-xs text-muted-foreground">
					{summary ? `${summary.under_1_hour_count} tiket selesai < 1 jam` : 'Memuat...'}
				</Card.Content>
			</Card.Root>

			<Card.Root class="flex h-full flex-col justify-between">
				<Card.Header class="pb-2">
					<Card.Description>Rata-Rata Durasi</Card.Description>
					<Card.Title
						class="truncate text-2xl font-bold tracking-tight tabular-nums"
						title={summary ? summary.average_duration_human : ''}
					>
						{summary ? summary.average_duration_human : '—'}
					</Card.Title>
				</Card.Header>
				<Card.Content class="pt-0 text-xs text-muted-foreground">
					{summary ? `${summary.average_duration_min} menit rata-rata` : 'Memuat...'}
				</Card.Content>
			</Card.Root>

			<Card.Root class="flex h-full flex-col justify-between">
				<Card.Header class="pb-2">
					<Card.Description>Tercepat / Terlama</Card.Description>
					<Card.Title
						class="flex items-baseline gap-1.5 overflow-hidden text-xl font-bold tracking-tight whitespace-nowrap tabular-nums"
						title={summary ? `${summary.min_duration_human} / ${summary.max_duration_human}` : ''}
					>
						{#if summary}
							<span class="truncate">{summary.min_duration_human}</span>
							<span class="shrink-0 font-normal text-muted-foreground/60">/</span>
							<span class="truncate">{summary.max_duration_human}</span>
						{:else}
							<span>—</span>
						{/if}
					</Card.Title>
				</Card.Header>
				<Card.Content class="pt-0 text-xs text-muted-foreground">
					Rentang durasi penyelesaian
				</Card.Content>
			</Card.Root>

			<Card.Root class="flex h-full flex-col justify-between">
				<Card.Header class="pb-2">
					<Card.Description>
						Tingkat Pelayanan ({summary?.target_label ?? '≤ 24 Jam'})
					</Card.Description>
					<Card.Title class="text-2xl font-bold tracking-tight text-emerald-600 tabular-nums">
						{summary ? `${summary.sla_compliance_rate}%` : '—'}
					</Card.Title>
				</Card.Header>
				<Card.Content class="pt-0 text-xs text-muted-foreground">
					{summary
						? `${summary.within_target_count ?? summary.under_24_hours_count} dari ${summary.total_closed} tiket`
						: ''}
				</Card.Content>
			</Card.Root>
			{/if}
		</div>

		<!-- Charts / Breakdown -->
		{#if chartData}
			<div class="grid gap-4 @4xl:grid-cols-2">
				<Card.Root>
					<Card.Header>
						<Card.Title class="text-base">Distribusi Durasi Pengerjaan</Card.Title>
					</Card.Header>
					<Card.Content class="space-y-3">
						{#each distributionItems as item (item.label)}
							<div class="space-y-1">
								<div class="flex justify-between text-xs">
									<span class="font-medium">{item.label}</span>
									<span class="text-muted-foreground">{item.count} tiket</span>
								</div>
								<div class="h-2.5 w-full overflow-hidden rounded-full bg-muted">
									<div
										class="h-full rounded-full transition-all {sopBarClass(item.color)}"
										style="width: {(item.count / maxDistCount) * 100}%"
									></div>
								</div>
							</div>
						{/each}
					</Card.Content>
				</Card.Root>

				<Card.Root>
					<Card.Header>
						<Card.Title class="text-base">Tren Rata-Rata Harian</Card.Title>
						<Card.Description>Rata-rata durasi penyelesaian (menit) per tanggal</Card.Description>
					</Card.Header>
					<Card.Content>
						{#if chartData.daily_trend.labels.length === 0}
							<p class="py-8 text-center text-sm text-muted-foreground">Belum ada data tren.</p>
						{:else}
							<div class="flex h-40 items-end gap-1.5 overflow-x-auto pb-2">
								{#each chartData.daily_trend.labels as label, idx (label)}
									{@const mins = chartData.daily_trend.avg_minutes[idx] ?? 0}
									{@const cnt = chartData.daily_trend.counts[idx] ?? 0}
									<div class="flex min-w-10 flex-1 flex-col items-center gap-1">
										<div
											class="w-full rounded-t bg-blue-600/80 transition-all hover:bg-blue-600"
											style="height: {Math.max(8, (mins / maxDailyMinutes) * 110)}px"
											title="{label}: {mins} mnt ({cnt} tiket)"
										></div>
										<span class="text-[10px] text-muted-foreground">{label}</span>
									</div>
								{/each}
							</div>
						{/if}
					</Card.Content>
				</Card.Root>
			</div>
		{/if}

		<!-- Tickets Table -->
		<Card.Root>
			<Card.Header class="flex flex-row items-center justify-between">
				<div>
					<Card.Title class="text-base">Rincian Tiket Selesai</Card.Title>
					<Card.Description>
						{ticketsRes ? `${ticketsRes.total_count} tiket ditemukan` : 'Memuat data...'}
					</Card.Description>
				</div>
			</Card.Header>
			<Card.Content>
				<div class="overflow-x-auto">
					<table class="w-full min-w-[680px] text-left text-sm">
						<thead class="border-b text-xs whitespace-nowrap text-muted-foreground uppercase">
							<tr>
								<th class="w-12 py-2 pr-3">No.</th>
								<th class="py-2 pr-4">Tiket</th>
								<th class="py-2 pr-4">Customer</th>
								<th class="py-2 pr-4">Agent</th>
								<th class="py-2 pr-4">Group</th>
								<th class="py-2 pr-4">Prioritas</th>
								<th class="py-2 pr-4">Selesai</th>
								<th class="py-2 text-right">Durasi</th>
							</tr>
						</thead>
						<tbody class="divide-y">
							{#if loading}
								{#each [1, 2, 3, 4, 5] as r (r)}
									<tr>
										<td colspan="8" class="py-2.5">
											<Skeleton class="h-5 w-full" />
										</td>
									</tr>
								{/each}
							{:else if !ticketsRes || ticketsRes.tickets.length === 0}
								<tr>
									<td colspan="8" class="py-8 text-center text-muted-foreground">
										Tidak ada tiket yang sesuai filter.
									</td>
								</tr>
							{:else}
								{#each ticketsRes.tickets as row, idx (row.id)}
									<tr class="animate-brisk-fade-up hover:bg-muted/40">
										<td class="py-2.5 pr-3 font-mono text-xs text-muted-foreground">{idx + 1}</td>
										<td class="py-2.5 pr-4">
											<div class="font-medium">#{row.number}</div>
											<div class="max-w-xs truncate text-xs text-muted-foreground">{row.title}</div>
										</td>
										<td class="py-2.5 pr-4 whitespace-nowrap">{row.customer_name}</td>
										<td class="py-2.5 pr-4 whitespace-nowrap">{row.owner_name}</td>
										<td class="py-2.5 pr-4 whitespace-nowrap">{row.group_name}</td>
										<td class="py-2.5 pr-4 whitespace-nowrap">
											<Badge variant="secondary">{row.priority_name}</Badge>
										</td>
										<td class="py-2.5 pr-4 text-xs whitespace-nowrap text-muted-foreground">{row.close_at}</td>
										<td class="py-2.5 text-right font-medium whitespace-nowrap">{row.duration_human}</td>
									</tr>
								{/each}
							{/if}
						</tbody>
					</table>
				</div>

				{#if ticketsRes && ticketsRes.total_pages > 1}
					<div class="mt-4 flex items-center justify-between border-t pt-4 text-sm">
						<span class="text-muted-foreground">
							Halaman {ticketsRes.page} dari {ticketsRes.total_pages}
						</span>
						<div class="flex gap-2">
							<Button
								variant="outline"
								size="sm"
								disabled={ticketsRes.page <= 1 || loading}
								onclick={() => loadTicketsPage((ticketsRes?.page ?? 1) - 1)}
							>
								Sebelumnya
							</Button>
							<Button
								variant="outline"
								size="sm"
								disabled={ticketsRes.page >= ticketsRes.total_pages || loading}
								onclick={() => loadTicketsPage((ticketsRes?.page ?? 1) + 1)}
							>
								Berikutnya
							</Button>
						</div>
					</div>
				{/if}
			</Card.Content>
		</Card.Root>
	</div>
{/if}
