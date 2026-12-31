<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { onMount } from 'svelte';
	import { slide, fade, fly, type TransitionConfig } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { page } from '$app/state';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { formatStateLabel } from '#lib/utils.js';
	import { sanitizeHtml } from '#lib/utils/sanitize.js';
	import { ticketReplySchema } from '#lib/schemas/security.js';
	import {
		MAX_ATTACHMENTS_PER_MESSAGE,
		SAFE_FILE_ACCEPT,
		fileToPendingAttachment,
		formatFileSize,
		isImageAttachment,
		validateAttachmentFile,
		type PendingAttachment
	} from '#lib/utils/attachments.js';
	import type {
		TicketRatingDetail,
		TicketSlaDetail,
		ZammadArticleAttachment,
		ZammadLookupItem,
		ZammadTicket,
		ZammadTicketArticle,
		ZammadUser
	} from '#lib/types/zammad.js';
	import UserAvatarHoverCard from '#lib/components/UserAvatarHoverCard.svelte';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import {
		ArrowLeft,
		Send,
		Paperclip,
		FileText,
		Download,
		X,
		AlertCircle,
		CheckCircle2,
		Clock,
		Lock,
		SlidersHorizontal,
		Star
	} from '@lucide/svelte';

	const ticketId = $derived(page.params.id);

	let ticket = $state<ZammadTicket | null>(null);
	let articles = $state<ZammadTicketArticle[]>([]);
	let usersById = $state<Record<string, ZammadUser>>({});
	let states = $state<ZammadLookupItem[]>([]);
	let editStateId = $state('');
	let slaDetail = $state<TicketSlaDetail | null>(null);
	let showSla = $state(false);
	let showStatus = $state(false);
	let settingsOpen = $state(false);
	let updatingStatus = $state(false);
	let isInternalNote = $state(false);
	let ratingDetail = $state<TicketRatingDetail | null>(null);
	let draftRatings = $state<Record<number, { rating: number; comment: string }>>({});
	let submittingRating = $state(false);

	let replyBody = $state('');
	let pendingAttachments = $state<PendingAttachment[]>([]);
	let fileInput: HTMLInputElement | undefined = $state();
	let lightboxImage = $state<{ url: string; filename: string } | null>(null);

	let loading = $state(true);
	let sending = $state(false);
	let errorMessage = $state<string | null>(null);
	let successMessage = $state<string | null>(null);
	let successTimer: ReturnType<typeof setTimeout> | null = null;

	function clearSuccess() {
		if (successTimer) {
			clearTimeout(successTimer);
			successTimer = null;
		}
		successMessage = null;
	}

	function showSuccess(msg: string, durationMs = 3200) {
		if (successTimer) clearTimeout(successTimer);
		successMessage = msg;
		successTimer = setTimeout(() => {
			successMessage = null;
			successTimer = null;
		}, durationMs);
	}

	async function loadTicket(silent = false) {
		if (!ticketId) return;
		if (!silent) {
			loading = true;
			errorMessage = null;
		}
		try {
			const [t, arts, freshUsers] = await Promise.all([
				api.get<ZammadTicket>(`/api/v1/tickets/${ticketId}?expand=true`),
				api.get<ZammadTicketArticle[]>(
					`/api/v1/ticket_articles/by_ticket/${ticketId}?expand=true`
				),
				api.get<Record<string, ZammadUser>>(`/api/v1/ticket_users/${ticketId}`).catch(() => ({}))
			]);
			ticket = t;
			articles = Array.isArray(arts) ? arts : [];
			usersById = freshUsers ?? {};
			if (!silent) editStateId = String(t.state_id);

			if (auth.isAgent) {
				void api
					.get<TicketSlaDetail>(`/api/v1/sla_reports/ticket_sla/${ticketId}`)
					.then((res) => {
						slaDetail = res;
					})
					.catch(() => {
						slaDetail = null;
					});
			} else if (String(t.state ?? '').toLowerCase() === 'closed') {
				void api
					.get<TicketRatingDetail>(`/api/v1/ticket_ratings/${ticketId}`)
					.then((res) => {
						ratingDetail = res;
					})
					.catch(() => {
						ratingDetail = null;
					});
			}
		} catch (err) {
			if (!silent) {
				errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat tiket.';
			}
		} finally {
			if (!silent) loading = false;
		}
	}

	async function handleFiles(event: Event) {
		const input = event.currentTarget as HTMLInputElement;
		const files = Array.from(input.files ?? []);
		input.value = '';
		for (const file of files) {
			if (pendingAttachments.length >= MAX_ATTACHMENTS_PER_MESSAGE) break;
			const err = validateAttachmentFile(file);
			if (err) {
				errorMessage = err;
				continue;
			}
			const pending = await fileToPendingAttachment(file);
			pendingAttachments = [...pendingAttachments, pending];
		}
	}

	async function handleSend(event: SubmitEvent) {
		event.preventDefault();
		if (!ticket || (!replyBody.trim() && pendingAttachments.length === 0)) return;

		const bodyText = replyBody.trim() || 'Mengirim lampiran.';
		const internalFlag = auth.isAgent ? isInternalNote : false;
		const parsed = ticketReplySchema.safeParse({ body: bodyText, internal: internalFlag });
		if (!parsed.success) {
			errorMessage = parsed.error.issues[0]?.message ?? 'Balasan tidak valid.';
			return;
		}

		sending = true;
		errorMessage = null;
		try {
			const payload: Record<string, unknown> = {
				ticket_id: ticket.id,
				body: parsed.data.body,
				type: 'note',
				internal: internalFlag,
				content_type: 'text/plain'
			};
			if (pendingAttachments.length > 0) {
				payload.attachments = pendingAttachments.map((a) => ({
					filename: a.filename,
					data: a.base64Data,
					'mime-type': a.mimeType
				}));
			}
			await api.post('/api/v1/ticket_articles', payload);
			replyBody = '';
			isInternalNote = false;
			pendingAttachments = [];
			showSuccess('Pesan telah terkirim');
			await loadTicket(true);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengirim balasan.';
		} finally {
			sending = false;
		}
	}

	async function handleSubmitRating(event: SubmitEvent) {
		event.preventDefault();
		if (!ticket || !ratingDetail?.can_rate) return;
		const missing = ratingDetail.participating_agents.find(
			(ag) => (draftRatings[ag.id]?.rating ?? 0) < 1
		);
		if (missing) {
			errorMessage = `Silakan pilih bintang (1-5) untuk ${missing.fullname || missing.firstname}.`;
			return;
		}
		submittingRating = true;
		errorMessage = null;
		try {
			await api.post('/api/v1/ticket_ratings', {
				ticket_id: ticket.id,
				ratings: draftRatings
			});
			showSuccess('Terima kasih atas penilaian Anda');
			const updated = await api
				.get<TicketRatingDetail>(`/api/v1/ticket_ratings/${ticket.id}`)
				.catch(() => null);
			if (updated) ratingDetail = updated;
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengirim penilaian.';
		} finally {
			submittingRating = false;
		}
	}

	async function updateState() {
		if (!ticket || !auth.isAgent || !editStateId) return;
		updatingStatus = true;
		try {
			await api.put(`/api/v1/tickets/${ticket.id}`, { state_id: Number(editStateId) });
			showStatus = false;
			await loadTicket(true);
		} finally {
			updatingStatus = false;
		}
	}

	function bubbleIn(
		_node: Element,
		{ isMe = false, duration = 340 }: { isMe?: boolean; duration?: number } = {}
	): TransitionConfig {
		const xOffset = isMe ? 16 : -16;
		return {
			duration,
			easing: cubicOut,
			css: (t, u) =>
				`opacity: ${Math.min(1, t * 1.15).toFixed(3)}; transform: translate3d(${(u * xOffset).toFixed(1)}px, ${(u * 12).toFixed(1)}px, 0) scale(${(0.94 + t * 0.06).toFixed(4)});`
		};
	}

	function formatTimeOnly(iso: string): string {
		const d = new Date(iso);
		if (Number.isNaN(d.getTime())) return '';
		return d.toLocaleTimeString(i18n.locale === 'id' ? 'id-ID' : 'en-US', {
			hour: '2-digit',
			minute: '2-digit'
		});
	}

	function formatDayDivider(iso: string): string {
		const d = new Date(iso);
		if (Number.isNaN(d.getTime())) return '';
		const today = new Date();
		const yesterday = new Date();
		yesterday.setDate(today.getDate() - 1);

		if (d.toDateString() === today.toDateString()) {
			return i18n.locale === 'id' ? 'Hari ini' : 'Today';
		}
		if (d.toDateString() === yesterday.toDateString()) {
			return i18n.locale === 'id' ? 'Kemarin' : 'Yesterday';
		}
		return d.toLocaleDateString(i18n.locale === 'id' ? 'id-ID' : 'en-US', {
			day: '2-digit',
			month: 'short',
			year: 'numeric'
		});
	}

	function shouldShowDateDivider(index: number): boolean {
		if (index === 0) return true;
		const prev = new Date(articles[index - 1].created_at).toDateString();
		const curr = new Date(articles[index].created_at).toDateString();
		return prev !== curr;
	}

	function attachmentUrl(articleId: number, att: ZammadArticleAttachment, inline = false): string {
		const base = `/api/v1/ticket_attachment/${ticket?.id}/${articleId}/${att.id}`;
		return inline ? `${base}?view=inline` : base;
	}

	onMount(() => {
		if (auth.isAgent) {
			void api
				.get<ZammadLookupItem[]>('/api/v1/ticket_states')
				.then((res) => (states = (res ?? []).filter((s) => s.active !== false)))
				.catch(() => {});
		}
		void loadTicket();
		const timer = setInterval(() => void loadTicket(true), 3000);
		return () => {
			clearInterval(timer);
			if (successTimer) clearTimeout(successTimer);
		};
	});
</script>

<svelte:head>
	<title>{branding.pageTitle(ticket ? `#${ticket.number}` : 'Chat Tiket')}</title>
</svelte:head>

<div class="-mt-3 flex min-h-[calc(100dvh-10.75rem-env(safe-area-inset-bottom))] flex-col gap-3">
	<div
		class="sticky top-13 z-20 -mx-3.5 flex items-center gap-2 border-b bg-background/95 px-3.5 py-2.5 backdrop-blur-md"
	>
		<a
			href="/mobile"
			aria-label="Kembali"
			class="flex min-h-11 min-w-11 shrink-0 items-center justify-center rounded-lg border bg-card"
		>
			<ArrowLeft class="size-4" />
		</a>
		<div class="min-w-0 flex-1">
			{#if ticket}
				<div class="flex items-center gap-1.5">
					<span class="font-mono text-[11px] text-muted-foreground">#{ticket.number}</span>
					<Badge class="h-4 px-1.5 text-[10px]">{formatStateLabel(ticket.state)}</Badge>
				</div>
				<h1 class="truncate text-sm font-bold">{ticket.title}</h1>
			{:else}
				<Skeleton class="h-4 w-40" />
			{/if}
		</div>
	</div>

	{#if errorMessage}
		<div class="flex items-center gap-2 rounded-lg border border-destructive/30 bg-destructive/10 p-2.5 text-xs text-destructive">
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	{#if loading && !ticket}
		<div class="space-y-2.5">
			<Skeleton class="h-16 w-4/5 rounded-2xl" />
			<Skeleton class="ml-auto h-16 w-4/5 rounded-2xl" />
		</div>
	{:else}
		<div class="space-y-2.5">
			{#each articles as article, idx (article.id)}
				{@const isMe = auth.user?.id !== undefined && article.created_by_id === auth.user.id}
				{@const sender = article.created_by_id ? usersById[String(article.created_by_id)] : null}
				{@const senderName =
					sender?.fullname ||
					[sender?.firstname, sender?.lastname].filter(Boolean).join(' ') ||
					article.created_by ||
					(i18n.locale === 'id' ? 'Pengguna' : 'User')}
				{@const avatarHash = isMe ? auth.user?.image : sender?.image}

				{#if shouldShowDateDivider(idx)}
					<div class="flex justify-center py-1">
						<span class="rounded-full border bg-card/90 px-2.5 py-0.5 text-[10px] font-medium text-muted-foreground shadow-2xs">
							{formatDayDivider(article.created_at)}
						</span>
					</div>
				{/if}

				<div
					in:bubbleIn={{ isMe }}
					class="flex items-start gap-2 {isMe ? 'justify-end' : 'justify-start'}"
				>
					{#if !isMe}
						<UserAvatarHoverCard
							userId={sender?.id ?? article.created_by_id}
							name={senderName}
							{avatarHash}
							side="left"
							disablePopover
						/>
					{/if}

					<div
						class="min-w-0 max-w-[78%] rounded-2xl border px-3 py-2 text-xs shadow-2xs {article.internal
							? 'border-amber-500/40 bg-amber-500/10'
							: isMe
								? 'rounded-tr-xs border-primary/25 bg-accent'
								: 'rounded-tl-xs bg-card'}"
					>
						<div class="mb-0.5 flex flex-wrap items-center gap-1.5">
							<p class="text-[11px] font-bold {isMe ? 'text-accent-foreground' : 'text-foreground'}">
								{senderName}
							</p>
							{#if article.internal}
								<Badge
									variant="outline"
									class="h-4 gap-0.5 border-amber-500/50 px-1.5 text-[9px] text-amber-700 dark:text-amber-300"
								>
									<Lock class="size-2.5" />
									Internal
								</Badge>
							{/if}
						</div>
						{#if article.content_type?.includes('html')}
							<div class="prose prose-xs dark:prose-invert max-w-none break-words [overflow-wrap:anywhere] leading-relaxed">
								{@html sanitizeHtml(article.body)}
							</div>
						{:else}
							<p class="whitespace-pre-wrap break-words [overflow-wrap:anywhere] leading-relaxed">{article.body}</p>
						{/if}

						{#if article.attachments && article.attachments.length > 0}
							<div class="mt-2 space-y-1.5">
								{#each article.attachments as att (att.id)}
									{#if isImageAttachment(att)}
										<button
											type="button"
											onclick={() =>
												(lightboxImage = {
													url: attachmentUrl(article.id, att, false),
													filename: att.filename
												})}
											class="block overflow-hidden rounded-lg border"
										>
											<img
												src={attachmentUrl(article.id, att, true)}
												alt={att.filename}
												class="max-h-44 w-full object-cover"
											/>
										</button>
									{:else}
										<a
											href={attachmentUrl(article.id, att, false)}
											download={att.filename}
											class="flex items-center gap-2 rounded-lg border bg-background/80 px-2 py-1.5 text-[11px]"
										>
											<FileText class="size-3.5 shrink-0 text-primary" />
											<span class="min-w-0 flex-1 truncate">{att.filename}</span>
											<Download class="size-3.5 shrink-0" />
										</a>
									{/if}
								{/each}
							</div>
						{/if}

						<div class="mt-1 flex justify-end">
							<span class="text-[10px] leading-none text-muted-foreground/80">
								{formatTimeOnly(article.created_at)}
							</span>
						</div>
					</div>

					{#if isMe}
						<UserAvatarHoverCard
							userId={sender?.id ?? article.created_by_id ?? auth.user?.id}
							name={senderName}
							{avatarHash}
							side="right"
							disablePopover
						/>
					{/if}
				</div>
			{/each}
		</div>

		{#if ratingDetail && (ratingDetail.can_rate || ratingDetail.has_rated)}
			<div class="rounded-xl border bg-card p-3.5 text-xs shadow-2xs">
				<div class="mb-2 flex items-center gap-1.5 font-semibold text-foreground">
					<Star class="size-4 text-amber-500" />
					<span>Penilaian Layanan</span>
				</div>
				{#if ratingDetail.has_rated}
					<div class="space-y-1.5">
						{#each Object.values(ratingDetail.existing_ratings) as r (r.agent_id)}
							<div class="rounded-lg bg-muted/50 px-3 py-2">
								<div class="flex items-center justify-between font-medium">
									<span>{r.agent_name}</span>
									<span class="text-amber-500">{r.rating} ★</span>
								</div>
								{#if r.comment}
									<p class="mt-0.5 text-[11px] text-muted-foreground break-words">{r.comment}</p>
								{/if}
							</div>
						{/each}
					</div>
				{:else if ratingDetail.can_rate}
					<form onsubmit={handleSubmitRating} class="space-y-2.5">
						{#each ratingDetail.participating_agents as agent (agent.id)}
							{@const selectedStar = draftRatings[agent.id]?.rating ?? 0}
							<div class="space-y-1.5 rounded-lg border p-2.5">
								<div class="flex items-center justify-between">
									<span class="font-medium">{agent.fullname || agent.firstname}</span>
									<span class="text-[11px] text-amber-600">
										{selectedStar > 0 ? `${selectedStar}/5 ★` : 'Pilih bintang'}
									</span>
								</div>
								<div class="flex gap-1">
									{#each [1, 2, 3, 4, 5] as star (star)}
										<button
											type="button"
											aria-label="{star} bintang"
											onclick={() => {
												if (!draftRatings[agent.id]) {
													draftRatings[agent.id] = { rating: star, comment: '' };
												} else {
													draftRatings[agent.id].rating = star;
												}
											}}
											class="flex min-h-11 min-w-11 items-center justify-center rounded-lg hover:bg-muted"
										>
											<Star
												class="size-5 {star <= selectedStar
													? 'fill-amber-400 text-amber-500'
													: 'text-muted-foreground/45'}"
											/>
										</button>
									{/each}
								</div>
							</div>
						{/each}
						<Button type="submit" size="sm" disabled={submittingRating} class="min-h-11 w-full text-xs">
							{submittingRating ? 'Mengirim...' : 'Kirim Rating'}
						</Button>
					</form>
				{/if}
			</div>
		{/if}

		<!-- Sticky Bottom Mobile Reply Box -->
		<form
			onsubmit={handleSend}
			class="sticky bottom-[calc(5.25rem+env(safe-area-inset-bottom))] z-20 mt-auto space-y-2 rounded-2xl border border-border/80 bg-card/92 p-3 shadow-[0_8px_28px_-10px_rgba(0,0,0,0.18)] backdrop-blur-xl"
		>
			{#if successMessage}
				<div
					transition:fly={{ y: 8, duration: 220, easing: cubicOut }}
					role="status"
					class="absolute inset-x-0 bottom-full mb-2 flex items-center justify-between gap-2 rounded-xl border border-emerald-500/35 bg-emerald-50/95 px-3 py-2 text-xs font-medium text-emerald-800 shadow-md shadow-emerald-900/5 backdrop-blur-md dark:bg-emerald-950/90 dark:text-emerald-200"
				>
					<div class="flex items-center gap-2">
						<CheckCircle2 class="size-3.5 shrink-0 text-emerald-600 dark:text-emerald-400" />
						<span>{successMessage}</span>
					</div>
					<button
						type="button"
						onclick={clearSuccess}
						aria-label="Tutup notifikasi"
						class="rounded p-0.5 text-emerald-700/70 transition-colors hover:bg-emerald-500/15 hover:text-emerald-900 dark:text-emerald-300/70"
					>
						<X class="size-3.5" />
					</button>
				</div>
			{/if}
			{#if showStatus && auth.isAgent && ticket && states.length > 0}
				<div
					transition:slide={{ duration: 200, easing: cubicOut }}
					class="space-y-2 rounded-lg border bg-background p-2.5 text-xs"
				>
					<div class="flex items-center justify-between gap-2">
						<span class="font-semibold text-foreground">Pilih Status Tiket</span>
						<Button
							type="button"
							size="sm"
							disabled={updatingStatus}
							onclick={updateState}
							class="h-6.5 px-2.5 text-[11px]"
						>
							{updatingStatus ? 'Menyimpan...' : 'Simpan'}
						</Button>
					</div>
					<div class="flex flex-wrap gap-1.5">
						{#each states as st (st.id)}
							{@const selected = editStateId === String(st.id)}
							<button
								type="button"
								disabled={updatingStatus}
								onclick={() => (editStateId = String(st.id))}
								class="rounded-full border px-2.5 py-1 text-[11px] font-medium capitalize transition-all duration-150 active:scale-95 {selected
									? 'border-primary bg-primary text-primary-foreground shadow-2xs'
									: 'bg-card text-foreground hover:border-primary/50'}"
							>
								{formatStateLabel(st.name)}
							</button>
						{/each}
					</div>
				</div>
			{/if}

			{#if showSla && auth.isAgent}
				<div
					transition:slide={{ duration: 200, easing: cubicOut }}
					class="flex items-center justify-between gap-2 rounded-lg border bg-background px-2.5 py-2 text-[11px]"
				>
					<div class="flex items-center gap-1.5 font-semibold text-foreground">
						<Clock class="size-3.5 text-primary" />
						<span>Waktu Pelayanan</span>
					</div>
					{#if slaDetail}
						<div class="flex items-center gap-2">
							<span class="font-medium text-foreground">{slaDetail.duration_human}</span>
							<Badge
								variant={slaDetail.is_closed ? 'secondary' : 'default'}
								class="h-4 px-1.5 text-[10px]"
							>
								{slaDetail.state_human}
							</Badge>
						</div>
					{:else}
						<span class="text-muted-foreground">Belum tersedia</span>
					{/if}
				</div>
			{/if}

			{#if pendingAttachments.length > 0}
				<div transition:slide={{ duration: 180, easing: cubicOut }} class="flex flex-wrap gap-1.5">
					{#each pendingAttachments as att (att.id)}
						<div class="flex items-center gap-1 rounded-md border bg-muted/40 px-2 py-1 text-[11px]">
							<span class="max-w-28 truncate">{att.filename}</span>
							<span class="text-muted-foreground">({formatFileSize(att.size)})</span>
							<button
								type="button"
								aria-label="Hapus lampiran"
								class="flex min-h-11 min-w-11 items-center justify-center rounded -my-2 -mr-2"
								onclick={() =>
									(pendingAttachments = pendingAttachments.filter((a) => a.id !== att.id))}
							>
								<X class="size-3.5" />
							</button>
						</div>
					{/each}
				</div>
			{/if}

			<textarea
				bind:value={replyBody}
				rows="2"
				disabled={sending}
				placeholder="Tulis Balasan"
				class="w-full rounded-md border border-input bg-background px-2.5 py-2 text-xs"
			></textarea>

			<div class="flex items-center justify-between gap-2">
				<input
					bind:this={fileInput}
					type="file"
					multiple
					accept={SAFE_FILE_ACCEPT}
					onchange={handleFiles}
					class="hidden"
				/>

				<div class="relative">
					{#if settingsOpen}
						<button
							type="button"
							aria-label="Tutup menu pengaturan"
							onclick={() => (settingsOpen = false)}
							class="fixed inset-0 z-20 cursor-default"
						></button>

						<div
							transition:fly={{ y: 10, duration: 200, easing: cubicOut }}
							class="absolute bottom-full left-0 z-30 mb-2 w-52 overflow-hidden rounded-2xl border border-border/80 bg-card/98 p-1.5 shadow-[0_14px_34px_-10px_rgba(0,0,0,0.28)] backdrop-blur-xl"
						>
							<button
								type="button"
								onclick={() => {
									settingsOpen = false;
									fileInput?.click();
								}}
								class="flex min-h-11 w-full items-center gap-2.5 rounded-xl px-3 text-left text-xs font-medium text-foreground transition-colors hover:bg-muted active:bg-muted/80"
							>
								<Paperclip class="size-4 shrink-0 text-primary" />
								<span class="flex-1">File</span>
								{#if pendingAttachments.length > 0}
									<span class="rounded-full bg-primary/15 px-1.5 py-0.5 text-[10px] font-semibold text-primary">
										{pendingAttachments.length}
									</span>
								{/if}
							</button>

							{#if auth.isAgent}
								<button
									type="button"
									onclick={() => {
										isInternalNote = !isInternalNote;
										settingsOpen = false;
									}}
									class="flex min-h-11 w-full items-center gap-2.5 rounded-xl px-3 text-left text-xs font-medium transition-colors hover:bg-muted active:bg-muted/80 {isInternalNote
										? 'bg-amber-500/12 text-amber-700 dark:text-amber-300'
										: 'text-foreground'}"
								>
									<Lock class="size-4 shrink-0 {isInternalNote ? 'text-amber-600 dark:text-amber-400' : 'text-muted-foreground'}" />
									<span class="flex-1">Internal</span>
									{#if isInternalNote}
										<span class="size-2 rounded-full bg-amber-500"></span>
									{/if}
								</button>

								<button
									type="button"
									onclick={() => {
										showStatus = !showStatus;
										if (showStatus) showSla = false;
										settingsOpen = false;
									}}
									class="flex min-h-11 w-full items-center gap-2.5 rounded-xl px-3 text-left text-xs font-medium transition-colors hover:bg-muted active:bg-muted/80 {showStatus
										? 'bg-primary/10 text-primary'
										: 'text-foreground'}"
								>
									<SlidersHorizontal class="size-4 shrink-0 {showStatus ? 'text-primary' : 'text-muted-foreground'}" />
									<span class="flex-1">Status</span>
								</button>

								<button
									type="button"
									onclick={() => {
										showSla = !showSla;
										if (showSla) showStatus = false;
										settingsOpen = false;
									}}
									class="flex min-h-11 w-full items-center gap-2.5 rounded-xl px-3 text-left text-xs font-medium transition-colors hover:bg-muted active:bg-muted/80 {showSla
										? 'bg-primary/10 text-primary'
										: 'text-foreground'}"
								>
									<Clock class="size-4 shrink-0 {showSla ? 'text-primary' : 'text-muted-foreground'}" />
									<span class="flex-1">Layanan</span>
								</button>
							{/if}
						</div>
					{/if}

					<Button
						type="button"
						variant={settingsOpen || isInternalNote || showStatus || showSla ? 'secondary' : 'outline'}
						size="sm"
						onclick={() => (settingsOpen = !settingsOpen)}
						aria-expanded={settingsOpen}
						class="min-h-11 rounded-xl px-3.5 text-xs font-semibold"
					>
						<SlidersHorizontal class="mr-1.5 size-3.5 transition-transform duration-200 {settingsOpen ? 'rotate-90 text-primary' : ''}" />
						<span>Pengaturan</span>
						{#if isInternalNote || pendingAttachments.length > 0}
							<span class="ml-1.5 size-1.5 rounded-full bg-primary"></span>
						{/if}
					</Button>
				</div>

				<Button
					type="submit"
					size="sm"
					disabled={sending || (!replyBody.trim() && pendingAttachments.length === 0)}
					class="min-h-11 rounded-xl px-4 text-xs font-semibold"
				>
					<Send class="mr-1.5 size-3.5" />
					{sending ? 'Mengirim...' : 'Kirim'}
				</Button>
			</div>
		</form>
	{/if}
</div>

{#if lightboxImage}
	<div
		transition:fade={{ duration: 180 }}
		role="dialog"
		aria-modal="true"
		class="fixed inset-0 z-50 flex flex-col items-center justify-center bg-black/85 p-4"
	>
		<button
			type="button"
			onclick={() => (lightboxImage = null)}
			class="mb-3 self-end rounded-full bg-white/15 p-2 text-white"
		>
			<X class="size-5" />
		</button>
		<img
			src={lightboxImage.url}
			alt={lightboxImage.filename}
			class="max-h-[75vh] max-w-full rounded-lg object-contain"
		/>
	</div>
{/if}
