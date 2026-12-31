<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { onMount } from 'svelte';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import type {
		AgentRatingSummary,
		TicketRatingDetail,
		ZammadTicket
	} from '#lib/types/zammad.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import { Star, AlertCircle, CheckCircle2, RefreshCw, Ticket } from '@lucide/svelte';

	// Agent / Admin state
	let summary = $state<AgentRatingSummary | null>(null);
	let loadingSummary = $state(false);
	let summaryError = $state<string | null>(null);

	// Customer state: auto-loaded closed tickets + their rating status
	interface CustomerTicketRatingItem {
		ticket: ZammadTicket;
		detail: TicketRatingDetail;
	}

	let customerItems = $state<CustomerTicketRatingItem[]>([]);
	let loadingCustomer = $state(false);
	let customerError = $state<string | null>(null);
	let submitSuccess = $state<string | null>(null);
	let submittingTicketId = $state<number | null>(null);
	let draftsByTicket = $state<
		Record<number, Record<number, { rating: number; comment: string }>>
	>({});

	async function loadAgentSummary() {
		if (!auth.user || !auth.isAgent) return;
		loadingSummary = true;
		summaryError = null;
		try {
			summary = await api.get<AgentRatingSummary>(`/api/v1/agent_rating/${auth.user.id}`);
		} catch (err) {
			if (err instanceof ApiError && err.status === 404) {
				summaryError =
					i18n.locale === 'id'
						? 'Endpoint /api/v1/agent_rating belum di-mount di backend (perlu route ticket_ratings.rb).'
						: 'Endpoint /api/v1/agent_rating is not mounted on the backend (requires ticket_ratings.rb route).';
			} else {
				summaryError =
					err instanceof ApiError
						? err.message
						: i18n.locale === 'id'
							? 'Gagal memuat ringkasan rating.'
							: 'Failed to load rating summary.';
			}
		} finally {
			loadingSummary = false;
		}
	}

	async function loadCustomerClosedTickets() {
		if (auth.isAgent || !auth.user) return;
		loadingCustomer = true;
		customerError = null;
		try {
			const tickets = await api.get<ZammadTicket[]>(
				'/api/v1/tickets?expand=true&sort_by=updated_at&order_by=desc&per_page=50'
			);
			const closedTickets = (Array.isArray(tickets) ? tickets : []).filter(
				(t) => (t.state ?? '').toLowerCase() === 'closed'
			);

			const details = await Promise.all(
				closedTickets.map(async (ticket) => {
					try {
						const detail = await api.get<TicketRatingDetail>(
							`/api/v1/ticket_ratings/${ticket.id}`
						);
						return { ticket, detail };
					} catch {
						return null;
					}
				})
			);

			const valid = details.filter((d): d is CustomerTicketRatingItem => d !== null);
			customerItems = valid;

			const nextDrafts: Record<number, Record<number, { rating: number; comment: string }>> = {};
			for (const item of valid) {
				const agentDrafts: Record<number, { rating: number; comment: string }> = {};
				for (const ag of item.detail.participating_agents) {
					agentDrafts[ag.id] = { rating: 5, comment: '' };
				}
				nextDrafts[item.ticket.id] = agentDrafts;
			}
			draftsByTicket = nextDrafts;
		} catch (err) {
			customerError =
				err instanceof ApiError
					? err.message
					: i18n.locale === 'id'
						? 'Gagal memuat daftar tiket Anda.'
						: 'Failed to load your tickets.';
		} finally {
			loadingCustomer = false;
		}
	}

	async function submitTicketRating(ticketId: number, event: SubmitEvent) {
		event.preventDefault();
		const ratingsPayload = draftsByTicket[ticketId];
		if (!ratingsPayload) return;

		submittingTicketId = ticketId;
		customerError = null;
		submitSuccess = null;
		try {
			const res = await api.post<{ message: string }>('/api/v1/ticket_ratings', {
				ticket_id: ticketId,
				ratings: ratingsPayload
			});
			submitSuccess =
				res.message ?? (i18n.locale === 'id' ? 'Rating berhasil disimpan.' : 'Rating saved successfully.');
			await loadCustomerClosedTickets();
		} catch (err) {
			customerError =
				err instanceof ApiError
					? err.message
					: i18n.locale === 'id'
						? 'Gagal mengirim rating.'
						: 'Failed to submit rating.';
		} finally {
			submittingTicketId = null;
		}
	}

	const pendingRatingItems = $derived(
		customerItems.filter((item) => !item.detail.has_rated && item.detail.can_rate)
	);
	const completedRatingItems = $derived(
		customerItems.filter((item) => item.detail.has_rated)
	);

	onMount(() => {
		if (auth.isAgent) {
			void loadAgentSummary();
		} else {
			void loadCustomerClosedTickets();
		}
	});
</script>

<svelte:head>
	<title>{i18n.locale === 'id' ? 'Rating Agen' : 'Agent Ratings'} — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-6">
	<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-2xl font-bold tracking-tight">
				{auth.isAgent
					? i18n.locale === 'id'
						? 'Performa Rating Saya'
						: 'My Rating Performance'
					: i18n.locale === 'id'
						? 'Beri Rating Layanan'
						: 'Rate Support Service'}
			</h2>
			<p class="text-sm text-muted-foreground">
				{auth.isAgent
					? i18n.locale === 'id'
						? 'Pantau ulasan dan kepuasan pelanggan terhadap penanganan tiket Anda.'
						: 'Track customer reviews and satisfaction with your ticket handling.'
					: i18n.locale === 'id'
						? 'Berikan penilaian untuk tiket Anda yang telah selesai ditangani petugas.'
						: 'Rate your tickets that have been resolved by support agents.'}
			</p>
		</div>

		{#if !auth.isAgent}
			<Button
				variant="outline"
				size="sm"
				class="shrink-0 self-start @xl:self-center"
				onclick={loadCustomerClosedTickets}
				disabled={loadingCustomer}
			>
				<RefreshCw class="mr-2 size-3.5 {loadingCustomer ? 'animate-spin' : ''}" />
				Refresh
			</Button>
		{/if}
	</div>

	{#if auth.isAgent}
		{#if summaryError}
			<div
				role="alert"
				class="flex items-center gap-2 rounded-md border border-amber-500/30 bg-amber-500/10 p-3 text-sm text-amber-800 dark:text-amber-200"
			>
				<AlertCircle class="size-4 shrink-0" />
				<span>{summaryError}</span>
			</div>
		{:else if loadingSummary}
			<div class="grid items-stretch gap-3.5 @3xl:grid-cols-3">
				<Card.Root class="flex h-full flex-col justify-between gap-2 py-4">
					<Card.Header class="space-y-1.5 px-5 pb-0">
						<Skeleton class="h-3.5 w-32" />
						<Skeleton class="h-9 w-24" />
					</Card.Header>
					<Card.Content class="space-y-1.5 px-5 pt-0">
						<Skeleton class="h-4 w-28" />
						<Skeleton class="h-3 w-40" />
					</Card.Content>
				</Card.Root>
				<Card.Root class="flex h-full flex-col justify-between gap-2.5 py-4 @3xl:col-span-2">
					<Card.Header class="px-5 pb-0"><Skeleton class="h-5 w-32" /></Card.Header>
					<Card.Content class="space-y-2 px-5 pt-0">
						{#each [1, 2, 3, 4, 5] as row (row)}
							<div class="flex items-center gap-3">
								<Skeleton class="h-3 w-10" />
								<Skeleton class="h-2 flex-1 rounded-full" />
								<Skeleton class="h-3 w-6" />
							</div>
						{/each}
					</Card.Content>
				</Card.Root>
			</div>
			<Card.Root class="gap-3 py-4">
				<Card.Header class="px-5 pb-0"><Skeleton class="h-5 w-32" /></Card.Header>
				<Card.Content class="space-y-3 px-5 pt-0">
					{#each [1, 2, 3] as row (row)}
						<Skeleton class="h-14 w-full" />
					{/each}
				</Card.Content>
			</Card.Root>
		{:else if summary && summary.is_agent}
			<div class="animate-brisk-fade-up grid items-stretch gap-3.5 @3xl:grid-cols-3">
				<Card.Root class="flex h-full flex-col justify-between gap-2 py-4">
					<Card.Header class="gap-2 px-5 pb-0">
						<Card.Description class="text-sm font-semibold text-foreground">{i18n.locale === 'id' ? 'Rata-Rata Rating Anda' : 'Your Average Rating'}</Card.Description>
						<Card.Title class="flex items-baseline gap-2 text-[2.6rem] leading-none font-bold tracking-tight tabular-nums">
							<span>{summary.average_rating.toFixed(1)}</span>
							<span class="text-lg font-medium text-muted-foreground">/ 5.0</span>
						</Card.Title>
					</Card.Header>
					<Card.Content class="space-y-2 px-5 pt-0">
						<div class="flex items-center gap-1.5 text-amber-500">
							{#each [1, 2, 3, 4, 5] as star (star)}
								<Star
									class="size-5 {star <= Math.round(summary.average_rating)
										? 'fill-amber-500'
										: 'text-muted'}"
								/>
							{/each}
						</div>
						<p class="text-xs text-muted-foreground">
							{i18n.locale === 'id'
								? `Dari total ${summary.total_ratings} ulasan pelanggan`
								: `Based on ${summary.total_ratings} customer ${summary.total_ratings === 1 ? 'review' : 'reviews'}`}
						</p>
					</Card.Content>
				</Card.Root>

				<Card.Root class="flex h-full flex-col justify-between gap-2.5 py-4 @3xl:col-span-2">
					<Card.Header class="px-5 pb-0">
						<Card.Title class="text-sm font-semibold">{i18n.locale === 'id' ? 'Penilaian' : 'Ratings'}</Card.Title>
					</Card.Header>
					<Card.Content class="space-y-1.5 px-5 pt-0">
						{#each [5, 4, 3, 2, 1] as stars (stars)}
							{@const count = summary.distribution[String(stars)] ?? 0}
							{@const pct =
								summary.total_ratings > 0 ? (count / summary.total_ratings) * 100 : 0}
							<div class="flex items-center gap-3 text-xs">
								<span class="w-10 font-medium tabular-nums">{stars} ★</span>
								<div class="h-2 flex-1 overflow-hidden rounded-full bg-muted">
									<div class="h-full rounded-full bg-amber-500" style="width: {pct}%"></div>
								</div>
								<span class="w-6 text-right text-muted-foreground tabular-nums">{count}</span>
							</div>
						{/each}
					</Card.Content>
				</Card.Root>
			</div>

			<Card.Root class="gap-3 py-4">
				<Card.Header class="px-5 pb-0">
					<Card.Title class="text-sm font-semibold">{i18n.locale === 'id' ? 'Ulasan Terbaru' : 'Recent Reviews'}</Card.Title>
				</Card.Header>
				<Card.Content class="px-5 pt-0">
					{#if summary.reviews.length === 0}
						<p class="py-6 text-center text-sm text-muted-foreground">{i18n.locale === 'id' ? 'Belum ada ulasan.' : 'No reviews yet.'}</p>
					{:else}
						<div class="divide-y">
							{#each summary.reviews as rev (rev.id)}
								<div class="space-y-1 py-3">
									<div class="flex items-center justify-between gap-2">
										<div class="flex items-center gap-2">
											<span class="font-medium">{rev.customer_name}</span>
											<Badge variant="outline">{i18n.locale === 'id' ? 'Tiket' : 'Ticket'} #{rev.ticket_number}</Badge>
										</div>
										<span class="text-sm font-semibold text-amber-500">{rev.rating} ★</span>
									</div>
									{#if rev.comment}
										<p class="text-sm text-foreground">{rev.comment}</p>
									{/if}
									<p class="text-xs text-muted-foreground">{rev.created_at}</p>
								</div>
							{/each}
						</div>
					{/if}
				</Card.Content>
			</Card.Root>
		{/if}
	{:else}
		<!-- CUSTOMER VIEW: Automatic list of user's closed tickets -->
		{#if customerError}
			<div class="flex items-center gap-2 rounded-md border border-destructive/30 bg-destructive/10 p-3 text-sm text-destructive">
				<AlertCircle class="size-4 shrink-0" />
				<span>{customerError}</span>
			</div>
		{/if}

		{#if submitSuccess}
			<div class="flex items-center gap-2 rounded-md border border-emerald-500/30 bg-emerald-500/10 p-3 text-sm text-emerald-700 dark:text-emerald-300">
				<CheckCircle2 class="size-4 shrink-0" />
				<span>{submitSuccess}</span>
			</div>
		{/if}

		{#if loadingCustomer}
			<div class="space-y-4">
				{#each [1, 2] as item (item)}
					<Card.Root>
						<Card.Header class="space-y-2">
							<Skeleton class="h-5 w-52" />
							<Skeleton class="h-4 w-32" />
						</Card.Header>
						<Card.Content><Skeleton class="h-20 w-full" /></Card.Content>
					</Card.Root>
				{/each}
			</div>
		{:else if customerItems.length === 0}
			<Card.Root class="animate-brisk-fade-up">
				<Card.Content class="flex flex-col items-center gap-2 py-12 text-center">
					<Ticket class="size-8 text-muted-foreground" />
					<p class="text-sm font-medium">{i18n.locale === 'id' ? 'Belum ada tiket selesai yang dapat dinilai' : 'No closed tickets to rate yet'}</p>
					<p class="text-xs text-muted-foreground">
						{#if i18n.locale === 'id'}
							Tiket Anda yang sudah berstatus <strong>closed</strong> akan otomatis muncul di sini.
						{:else}
							Your tickets with status <strong>closed</strong> will automatically appear here.
						{/if}
					</p>
				</Card.Content>
			</Card.Root>
		{:else}
			<div class="animate-brisk-fade-up space-y-6">
				<!-- Menunggu Penilaian -->
				<div class="space-y-3">
					<div class="flex items-center justify-between">
						<h3 class="text-base font-semibold">{i18n.locale === 'id' ? 'Menunggu Penilaian' : 'Awaiting Rating'}</h3>
						<Badge variant="default">
							{pendingRatingItems.length} {i18n.locale === 'id' ? 'tiket' : pendingRatingItems.length === 1 ? 'ticket' : 'tickets'}
						</Badge>
					</div>

					{#if pendingRatingItems.length === 0}
						<Card.Root>
							<Card.Content class="py-6 text-center text-sm text-muted-foreground">
								{i18n.locale === 'id'
									? 'Semua tiket selesai Anda sudah diberi penilaian. Terima kasih!'
									: 'All of your closed tickets have been rated. Thank you!'}
							</Card.Content>
						</Card.Root>
					{:else}
						{#each pendingRatingItems as item (item.ticket.id)}
							<Card.Root>
								<Card.Header class="pb-3">
									<div class="flex flex-wrap items-center justify-between gap-2">
										<a
											href="/tickets/{item.ticket.id}"
											class="font-semibold text-foreground hover:text-primary hover:underline"
										>
											<span class="text-primary">#{item.ticket.number}</span> — {item.ticket.title}
										</a>
										<Badge variant="outline">{i18n.locale === 'id' ? 'Belum Dinilai' : 'Unrated'}</Badge>
									</div>
								</Card.Header>
								<Card.Content>
									{#if item.detail.participating_agents.length === 0}
										<p class="text-sm text-muted-foreground">
											{i18n.locale === 'id'
												? 'Belum ada petugas yang membalas tiket ini untuk dinilai.'
												: 'No agents have replied to this ticket yet.'}
										</p>
									{:else}
										<form
											onsubmit={(e) => submitTicketRating(item.ticket.id, e)}
											class="space-y-3"
										>
											{#each item.detail.participating_agents as agent (agent.id)}
												{@const draft = draftsByTicket[item.ticket.id]?.[agent.id]}
												<div class="space-y-2 rounded-lg border bg-muted/20 p-3">
													<div class="flex flex-wrap items-center justify-between gap-2">
														<span class="text-sm font-medium">
															{i18n.locale === 'id' ? 'Petugas' : 'Agent'}: {agent.fullname || agent.firstname}
														</span>
														<div class="flex items-center gap-1">
															<Label class="mr-1 text-xs">Rating:</Label>
															{#each [1, 2, 3, 4, 5] as star (star)}
																<button
																	type="button"
																	onclick={() => {
																		if (draftsByTicket[item.ticket.id]?.[agent.id]) {
																			draftsByTicket[item.ticket.id][agent.id].rating = star;
																		}
																	}}
																	class="rounded p-1 hover:bg-muted"
																	aria-label="{star} {i18n.locale === 'id' ? 'bintang' : 'stars'}"
																>
																	<Star
																		class="size-5 {star <= (draft?.rating ?? 5)
																			? 'fill-amber-500 text-amber-500'
																			: 'text-muted-foreground'}"
																	/>
																</button>
															{/each}
														</div>
													</div>
													<Input
														type="text"
														placeholder={i18n.locale === 'id' ? 'Tulis komentar ulasan Anda (opsional)...' : 'Write your review comment (optional)...'}
														value={draft?.comment ?? ''}
														oninput={(e) => {
															if (draftsByTicket[item.ticket.id]?.[agent.id]) {
																draftsByTicket[item.ticket.id][agent.id].comment =
																	e.currentTarget.value;
															}
														}}
													/>
												</div>
											{/each}
											<div class="flex justify-end">
												<Button
													type="submit"
													size="sm"
													disabled={submittingTicketId === item.ticket.id}
												>
													{submittingTicketId === item.ticket.id
														? i18n.locale === 'id'
															? 'Mengirim...'
															: 'Submitting...'
														: i18n.locale === 'id'
															? 'Kirim Penilaian'
															: 'Submit Rating'}
												</Button>
											</div>
										</form>
									{/if}
								</Card.Content>
							</Card.Root>
						{/each}
					{/if}
				</div>

				<!-- Sudah Dinilai -->
				{#if completedRatingItems.length > 0}
					<div class="space-y-3">
						<div class="flex items-center justify-between">
							<h3 class="text-base font-semibold">{i18n.locale === 'id' ? 'Sudah Diberi Rating' : 'Rated Tickets'}</h3>
							<Badge variant="secondary">
								{completedRatingItems.length} {i18n.locale === 'id' ? 'tiket' : completedRatingItems.length === 1 ? 'ticket' : 'tickets'}
							</Badge>
						</div>

						{#each completedRatingItems as item (item.ticket.id)}
							<Card.Root>
								<Card.Header class="pb-2">
									<div class="flex flex-wrap items-center justify-between gap-2">
										<a
											href="/tickets/{item.ticket.id}"
											class="font-semibold text-foreground hover:text-primary hover:underline"
										>
											<span class="text-primary">#{item.ticket.number}</span> — {item.ticket.title}
										</a>
										<Badge variant="secondary">{i18n.locale === 'id' ? 'Sudah Dinilai' : 'Rated'}</Badge>
									</div>
								</Card.Header>
								<Card.Content class="space-y-2">
									{#each Object.values(item.detail.existing_ratings) as r (r.agent_id)}
										<div class="rounded-md bg-muted/50 p-3 text-sm">
											<div class="flex items-center justify-between">
												<span class="font-medium">{r.agent_name}</span>
												<span class="font-semibold text-amber-500">{r.rating} ★</span>
											</div>
											{#if r.comment}
												<p class="mt-1 text-xs text-muted-foreground">{r.comment}</p>
											{/if}
										</div>
									{/each}
								</Card.Content>
							</Card.Root>
						{/each}
					</div>
				{/if}
			</div>
		{/if}
	{/if}
</div>
