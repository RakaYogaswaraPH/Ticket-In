<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { slide, fade, fly } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { page } from '$app/state';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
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
		SlidersHorizontal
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
	let updatingStatus = $state(false);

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
		const parsed = ticketReplySchema.safeParse({ body: bodyText, internal: false });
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
				internal: false,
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
			pendingAttachments = [];
			showSuccess('Pesan telah terkirim');
			await loadTicket(true);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengirim balasan.';
		} finally {
			sending = false;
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

<div class="-mt-3 space-y-3">
	<div
		class="sticky top-13 z-20 -mx-3.5 flex items-center gap-2 border-b bg-background/95 px-3.5 py-2.5 backdrop-blur-md"
	>
		<a
			href="/mobile"
			aria-label="Kembali"
			class="flex size-8 shrink-0 items-center justify-center rounded-lg border bg-card"
		>
			<ArrowLeft class="size-4" />
		</a>
		<div class="min-w-0 flex-1">
			{#if ticket}
				<div class="flex items-center gap-1.5">
					<span class="font-mono text-[11px] text-muted-foreground">#{ticket.number}</span>
					<Badge class="h-4 px-1.5 text-[10px]">{ticket.state}</Badge>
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
			{#each articles as article (article.id)}
				{@const isMe = auth.user?.id !== undefined && article.created_by_id === auth.user.id}
				{@const sender = article.created_by_id ? usersById[String(article.created_by_id)] : null}
				{@const senderName =
					sender?.fullname ||
					[sender?.firstname, sender?.lastname].filter(Boolean).join(' ') ||
					article.created_by ||
					'Pengguna'}
				{@const avatarHash = isMe ? auth.user?.image : sender?.image}

				<div class="flex items-start gap-2 {isMe ? 'justify-end' : 'justify-start'}">
					{#if !isMe}
						<UserAvatarHoverCard
							userId={sender?.id ?? article.created_by_id}
							name={senderName}
							{avatarHash}
							side="left"
						/>
					{/if}

					<div
						class="max-w-[78%] rounded-2xl border px-3 py-2 text-xs shadow-2xs {isMe
							? 'rounded-tr-xs border-primary/25 bg-accent'
							: 'rounded-tl-xs bg-card'}"
					>
						<p class="mb-0.5 text-[11px] font-bold {isMe ? 'text-accent-foreground' : 'text-foreground'}">
							{senderName}
						</p>
						{#if article.content_type?.includes('html')}
							<div class="prose prose-xs dark:prose-invert max-w-none break-words leading-relaxed">
								{@html sanitizeHtml(article.body)}
							</div>
						{:else}
							<p class="whitespace-pre-wrap leading-relaxed">{article.body}</p>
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
					</div>

					{#if isMe}
						<UserAvatarHoverCard
							userId={sender?.id ?? article.created_by_id ?? auth.user?.id}
							name={senderName}
							{avatarHash}
							side="right"
						/>
					{/if}
				</div>
			{/each}
		</div>

		<!-- Sticky Mobile Reply Box -->
		<form
			onsubmit={handleSend}
			class="sticky bottom-16 z-20 space-y-2 rounded-xl border bg-card/95 p-2.5 shadow-md shadow-black/5 backdrop-blur-md"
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
								{st.name}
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
								onclick={() =>
									(pendingAttachments = pendingAttachments.filter((a) => a.id !== att.id))}
							>
								<X class="size-3" />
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
				<div class="flex items-center gap-1.5">
					<Button
						type="button"
						variant="outline"
						size="sm"
						onclick={() => fileInput?.click()}
						class="h-8 text-xs"
					>
						<Paperclip class="mr-1 size-3.5" />
						File
					</Button>
					{#if auth.isAgent}
						<Button
							type="button"
							variant={showStatus ? 'default' : 'outline'}
							size="sm"
							onclick={() => {
								showStatus = !showStatus;
								if (showStatus) showSla = false;
							}}
							class="h-8 px-2.5 text-xs"
						>
							<SlidersHorizontal class="mr-1 size-3.5" />
							Status
						</Button>
						<Button
							type="button"
							variant={showSla ? 'default' : 'outline'}
							size="sm"
							onclick={() => {
								showSla = !showSla;
								if (showSla) showStatus = false;
							}}
							class="h-8 px-2.5 text-xs"
						>
							<Clock class="mr-1 size-3.5" />
							Waktu Pelayanan
						</Button>
					{/if}
				</div>
				<Button
					type="submit"
					size="sm"
					disabled={sending || (!replyBody.trim() && pendingAttachments.length === 0)}
					class="h-8 text-xs"
				>
					<Send class="mr-1 size-3.5" />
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
