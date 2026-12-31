<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { onMount } from 'svelte';
	import { fade, fly, slide, type TransitionConfig } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { page } from '$app/state';
	import { goto } from '$app/navigation';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { formatPriorityLabel, formatStateLabel } from '#lib/utils.js';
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
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import UserAvatarHoverCard from '#lib/components/UserAvatarHoverCard.svelte';
	import {
		ArrowLeft,
		Send,
		Clock,
		Star,
		AlertCircle,
		CheckCircle2,
		Lock,
		RefreshCw,
		Paperclip,
		FileText,
		Download,
		X,
		ZoomIn,
		ChevronDown
	} from '@lucide/svelte';

	const ticketId = $derived(page.params.id);

	let ticket = $state<ZammadTicket | null>(null);
	let articles = $state<ZammadTicketArticle[]>([]);
	let usersById = $state<Record<string, ZammadUser>>({});
	let slaDetail = $state<TicketSlaDetail | null>(null);
	let ratingDetail = $state<TicketRatingDetail | null>(null);
	let agentsDropdownOpen = $state(false);

	interface ParticipatingAgent {
		key: string;
		id?: number;
		name: string;
	}

	const participatingAgents = $derived.by((): ParticipatingAgent[] => {
		if (!ticket) return [];
		const map = new Map<string, ParticipatingAgent>();
		const custId = ticket.customer_id;
		const custLogin = (ticket.customer ?? '').trim().toLowerCase();

		const addAgent = (id: number | undefined, rawName: string | undefined) => {
			const cleanName = (rawName ?? '').trim();
			if (!cleanName || cleanName === '-') return;
			if (id && (id === 1 || (custId && id === custId))) return;
			if (!id && custLogin && cleanName.toLowerCase() === custLogin) return;
			const key = id ? `id:${id}` : `name:${cleanName.toLowerCase()}`;
			if (!map.has(key)) {
				map.set(key, { key, id, name: cleanName });
			}
		};

		// 1. Ticket owner / resolved handler
		if (ticket.owner_id && ticket.owner_id !== 1 && ticket.owner_id !== custId) {
			const ownerUser = usersById[String(ticket.owner_id)];
			const ownerName =
				ownerUser?.fullname ||
				[ownerUser?.firstname, ownerUser?.lastname].filter(Boolean).join(' ') ||
				ticket.handled_by_name ||
				ticket.owner ||
				ticket.handled_by;
			addAgent(ticket.owner_id, ownerName);
		} else if (ticket.handled_by && ticket.handled_by !== '-') {
			addAgent(undefined, ticket.handled_by_name || ticket.handled_by);
		}

		// 2. Any non-customer user who posted an article/message in this ticket
		for (const art of articles) {
			const uid = art.created_by_id;
			if (!uid || uid === 1 || (custId && uid === custId)) continue;
			const u = usersById[String(uid)];
			const name =
				u?.fullname ||
				[u?.firstname, u?.lastname].filter(Boolean).join(' ') ||
				(art.created_by && art.created_by !== '-' ? art.created_by : '') ||
				(art.from && art.from !== '-' ? art.from : '');
			if (name) {
				addAgent(uid, name);
			}
		}

		return Array.from(map.values());
	});

	let states = $state<ZammadLookupItem[]>([]);
	let priorities = $state<ZammadLookupItem[]>([]);
	let groups = $state<ZammadLookupItem[]>([]);

	let editStateId = $state('');
	let editPriorityId = $state('');
	let editGroupId = $state('');

	let replyBody = $state('');
	let isInternalNote = $state(false);
	let pendingAttachments = $state<PendingAttachment[]>([]);
	let fileInput: HTMLInputElement | undefined = $state();
	let lightboxImage = $state<{ url: string; filename: string; size?: string | number } | null>(null);
	let draftRatings = $state<Record<number, { rating: number; comment: string }>>({});
	let hoverRatings = $state<Record<number, number>>({});
	let ratingWarning = $state<string | null>(null);
	let lastDraftTicketId = $state<string | null>(null);

	let loading = $state(true);
	let sendingReply = $state(false);
	let updatingProps = $state(false);
	let submittingRating = $state(false);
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

	async function loadTicketData(silent = false) {
		if (!ticketId) return;
		if (!silent) {
			loading = true;
			errorMessage = null;
		}

		try {
			const [t, fullRes, arts, freshUsers] = await Promise.all([
				api.get<ZammadTicket>(`/api/v1/tickets/${ticketId}?expand=true`),
				api.get<{ assets?: { User?: Record<string, ZammadUser> } }>(
					`/api/v1/tickets/${ticketId}?full=true`
				),
				api.get<ZammadTicketArticle[]>(
					`/api/v1/ticket_articles/by_ticket/${ticketId}?expand=true`
				),
				api.get<Record<string, ZammadUser>>(`/api/v1/ticket_users/${ticketId}`).catch(() => ({}))
			]);
			ticket = t;
			usersById = {
				...(fullRes?.assets?.User ?? {}),
				...(freshUsers ?? {})
			};
			articles = Array.isArray(arts) ? arts : [];
			if (!silent) {
				editStateId = String(t.state_id);
				editPriorityId = String(t.priority_id);
				editGroupId = String(t.group_id);
			}

			const sideCalls: Promise<void>[] = [];

			if (auth.isAgent) {
				sideCalls.push(
					api
						.get<TicketSlaDetail>(`/api/v1/sla_reports/ticket_sla/${ticketId}`)
						.then((res) => {
							slaDetail = res;
						})
						.catch(() => {
							slaDetail = null;
						})
				);
			}

			sideCalls.push(
				api
					.get<TicketRatingDetail>(`/api/v1/ticket_ratings/${ticketId}`)
					.then((res) => {
						ratingDetail = res;
						const switchedTicket = lastDraftTicketId !== String(ticketId);
						if (switchedTicket) {
							lastDraftTicketId = String(ticketId);
							hoverRatings = {};
							ratingWarning = null;
						}
						const nextDraft: Record<number, { rating: number; comment: string }> = {};
						let changed = switchedTicket;
						for (const ag of res.participating_agents) {
							const existing = switchedTicket ? undefined : draftRatings[ag.id];
							if (existing) {
								nextDraft[ag.id] = existing;
							} else {
								nextDraft[ag.id] = { rating: 0, comment: '' };
								changed = true;
							}
						}
						if (changed || Object.keys(draftRatings).length !== Object.keys(nextDraft).length) {
							draftRatings = nextDraft;
						}
					})
					.catch(() => {
						if (!silent) ratingDetail = null;
					})
			);

			await Promise.all(sideCalls);
		} catch (err) {
			if (!silent) {
				errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat detail tiket.';
			}
		} finally {
			if (!silent) {
				loading = false;
			}
		}
	}

	async function loadLookups() {
		if (!auth.isAgent) return;
		try {
			const [sRes, pRes, gRes] = await Promise.all([
				api.get<ZammadLookupItem[]>('/api/v1/ticket_states'),
				api.get<ZammadLookupItem[]>('/api/v1/ticket_priorities'),
				api.get<ZammadLookupItem[]>('/api/v1/groups')
			]);
			states = (sRes ?? []).filter((s) => s.active !== false);
			priorities = (pRes ?? []).filter((p) => p.active !== false);
			groups = (gRes ?? []).filter((g) => g.active !== false);
		} catch {
			// Ignore lookup errors
		}
	}

	async function handleFilesSelected(event: Event) {
		const input = event.currentTarget as HTMLInputElement;
		const files = Array.from(input.files ?? []);
		input.value = '';
		if (files.length === 0) return;

		errorMessage = null;
		for (const file of files) {
			if (pendingAttachments.length >= MAX_ATTACHMENTS_PER_MESSAGE) {
				errorMessage = `Maksimal ${MAX_ATTACHMENTS_PER_MESSAGE} lampiran per pesan.`;
				break;
			}
			const validationError = validateAttachmentFile(file);
			if (validationError) {
				errorMessage = validationError;
				continue;
			}
			try {
				const pending = await fileToPendingAttachment(file);
				pendingAttachments = [...pendingAttachments, pending];
			} catch (err) {
				errorMessage = err instanceof Error ? err.message : 'Gagal memproses file.';
			}
		}
	}

	function removePendingAttachment(id: string) {
		pendingAttachments = pendingAttachments.filter((a) => a.id !== id);
	}

	function bubbleIn(
		_node: Element,
		{ isMe = false, duration = 340 }: { isMe?: boolean; duration?: number } = {}
	): TransitionConfig {
		const xOffset = isMe ? 18 : -18;
		return {
			duration,
			easing: cubicOut,
			css: (t, u) =>
				`opacity: ${Math.min(1, t * 1.15).toFixed(3)}; transform: translate3d(${(u * xOffset).toFixed(1)}px, ${(u * 14).toFixed(1)}px, 0) scale(${(0.94 + t * 0.06).toFixed(4)});`
		};
	}

	function attachmentUrl(articleId: number, att: ZammadArticleAttachment, inline = false): string {
		const base = `/api/v1/ticket_attachment/${ticket?.id}/${articleId}/${att.id}`;
		return inline ? `${base}?view=inline` : base;
	}

	async function handleSendReply(event: SubmitEvent) {
		event.preventDefault();
		if (!ticket || (!replyBody.trim() && pendingAttachments.length === 0)) return;

		sendingReply = true;
		errorMessage = null;
		successMessage = null;

		try {
			const bodyText = replyBody.trim() || 'Mengirim lampiran.';
			const parsed = ticketReplySchema.safeParse({
				body: bodyText,
				internal: auth.isAgent ? isInternalNote : false
			});
			if (!parsed.success) {
				errorMessage = parsed.error.issues[0]?.message ?? 'Isi balasan tidak valid.';
				sendingReply = false;
				return;
			}
			const payload: Record<string, unknown> = {
				ticket_id: ticket.id,
				body: parsed.data.body,
				type: 'note',
				internal: parsed.data.internal,
				content_type: 'text/plain'
			};

			if (pendingAttachments.length > 0) {
				payload.attachments = pendingAttachments.map((att) => ({
					filename: att.filename,
					data: att.base64Data,
					'mime-type': att.mimeType
				}));
			}

			await api.post('/api/v1/ticket_articles', payload);
			replyBody = '';
			isInternalNote = false;
			pendingAttachments = [];
			showSuccess('Pesan telah terkirim');
			await loadTicketData(true);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengirim balasan.';
		} finally {
			sendingReply = false;
		}
	}

	async function handleUpdateProperties(event: SubmitEvent) {
		event.preventDefault();
		if (!ticket || !auth.isAgent) return;

		updatingProps = true;
		errorMessage = null;
		clearSuccess();

		try {
			await api.put(`/api/v1/tickets/${ticket.id}`, {
				state_id: Number(editStateId),
				priority_id: Number(editPriorityId),
				group_id: Number(editGroupId)
			});
			showSuccess('Properti tiket berhasil diperbarui.');
			await loadTicketData();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memperbarui tiket.';
		} finally {
			updatingProps = false;
		}
	}

	async function handleSubmitRating(event: SubmitEvent) {
		event.preventDefault();
		if (!ratingDetail) return;

		const unratedAgents = ratingDetail.participating_agents.filter(
			(ag) => (draftRatings[ag.id]?.rating ?? 0) < 1
		);
		if (unratedAgents.length > 0) {
			const names = unratedAgents.map((a) => a.fullname || a.firstname).join(', ');
			ratingWarning =
				ratingDetail.participating_agents.length > 1
					? `Silakan pilih penilaian bintang (1–5) untuk ${names} terlebih dahulu.`
					: 'Silakan pilih penilaian bintang (1–5) terlebih dahulu sebelum mengirim.';
			return;
		}

		submittingRating = true;
		ratingWarning = null;
		errorMessage = null;
		clearSuccess();

		try {
			const res = await api.post<{ message: string }>('/api/v1/ticket_ratings', {
				ticket_id: ratingDetail.ticket_id,
				ratings: draftRatings
			});
			showSuccess(res.message ?? 'Rating berhasil disimpan.');
			await loadTicketData();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan rating.';
		} finally {
			submittingRating = false;
		}
	}

	function stripHtml(raw: string): string {
		return raw.replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim();
	}

	function formatTimeOnly(iso: string): string {
		const d = new Date(iso);
		if (Number.isNaN(d.getTime())) return '';
		return d.toLocaleTimeString('id-ID', {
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

		if (d.toDateString() === today.toDateString()) return 'Hari ini';
		if (d.toDateString() === yesterday.toDateString()) return 'Kemarin';
		return d.toLocaleDateString('id-ID', {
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

	function senderUser(article: ZammadTicketArticle): ZammadUser | null {
		if (!article.created_by_id) return null;
		return usersById[String(article.created_by_id)] ?? null;
	}

	function senderInitials(name: string): string {
		return (
			name
				.split(' ')
				.map((p) => p[0])
				.filter(Boolean)
				.slice(0, 2)
				.join('')
				.toUpperCase() || 'U'
		);
	}

	function formatDate(iso: string): string {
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

	onMount(() => {
		void loadLookups();
		void loadTicketData();

		const handleTicketUpdated = () => {
			void loadTicketData(false);
		};
		window.addEventListener('brisk:ticket-updated', handleTicketUpdated);

		// Real-time chat polling every 3 seconds
		const interval = setInterval(() => {
			void loadTicketData(true);
		}, 3000);

		return () => {
			clearInterval(interval);
			window.removeEventListener('brisk:ticket-updated', handleTicketUpdated);
			if (successTimer) clearTimeout(successTimer);
		};
	});
</script>

<svelte:head>
	<title>{ticket ? `#${ticket.number} — ${ticket.title}` : 'Detail Tiket'} — {branding.config.app_name}</title>
</svelte:head>

<div class="-mt-4 space-y-6 lg:-mt-6">
	<div
		class="sticky top-16 z-20 -mx-4 flex flex-wrap items-center justify-between gap-3 border-b bg-background/95 px-4 py-3 backdrop-blur-md sm:-mx-5 sm:px-5 lg:-mx-6 lg:px-6"
	>
		<div class="flex min-w-0 flex-1 items-center gap-3">
			<Button variant="outline" size="icon" href="/tickets" aria-label="Kembali" class="shrink-0">
				<ArrowLeft class="size-4" />
			</Button>
			<div class="min-w-0">
				{#if ticket}
					<div class="flex flex-wrap items-center gap-2">
						<span class="text-sm font-semibold text-muted-foreground">#{ticket.number}</span>
						<Badge class="capitalize">{formatStateLabel(ticket.state ?? 'open')}</Badge>
						<Badge variant="outline">{formatPriorityLabel(ticket.priority)}</Badge>
					</div>
					<h2 class="truncate text-lg font-bold tracking-tight sm:text-2xl">{ticket.title}</h2>
				{:else}
					<h2 class="text-xl font-bold">Detail Tiket</h2>
				{/if}
			</div>
		</div>

		<Button
			variant="outline"
			size="sm"
			onclick={() => loadTicketData(false)}
			disabled={loading}
			class="shrink-0"
		>
			<RefreshCw class="mr-2 size-3.5 {loading ? 'animate-spin' : ''}" />
			Refresh
		</Button>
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

	{#if loading && !ticket}
		<div class="grid gap-6 @4xl:grid-cols-3">
			<div class="space-y-4 @4xl:col-span-2">
				{#each [1, 2] as item (item)}
					<Card.Root>
						<Card.Header class="space-y-2 pb-2">
							<Skeleton class="h-4 w-40" />
						</Card.Header>
						<Card.Content class="space-y-2">
							<Skeleton class="h-4 w-full" />
							<Skeleton class="h-4 w-3/4" />
						</Card.Content>
					</Card.Root>
				{/each}
			</div>
			<div class="space-y-4">
				<Card.Root>
					<Card.Header><Skeleton class="h-5 w-32" /></Card.Header>
					<Card.Content class="space-y-3">
						<Skeleton class="h-4 w-full" />
						<Skeleton class="h-4 w-full" />
						<Skeleton class="h-4 w-2/3" />
					</Card.Content>
				</Card.Root>
			</div>
		</div>
	{:else if ticket}
		<div class="animate-brisk-fade-up grid gap-6 @4xl:grid-cols-3">
			<!-- Left: Clean Chat Bubbles Directly on Page (no outer Card wrapper) -->
			<div class="flex min-h-[calc(100dvh-13.5rem)] min-w-0 flex-col gap-6 @4xl:col-span-2">
				<div class="flex-1 space-y-3">
					{#if articles.length === 0}
						<Card.Root>
							<Card.Content class="py-8 text-center text-sm text-muted-foreground">
								Belum ada percakapan di tiket ini.
							</Card.Content>
						</Card.Root>
					{:else}
						{#each articles as article, idx (article.id)}
							{@const isMe =
								auth.user?.id !== undefined && article.created_by_id === auth.user.id}
							{@const sender = senderUser(article)}
							{@const senderName =
								sender?.fullname ||
								[sender?.firstname, sender?.lastname].filter(Boolean).join(' ') ||
								(article.created_by && article.created_by !== '-' ? article.created_by : '') ||
								(article.from && article.from !== '-' ? article.from : '') ||
								(i18n.locale === 'id' ? 'Pengguna' : 'User')}
							{@const avatarHash = isMe ? auth.user?.image : sender?.image}

							{#if shouldShowDateDivider(idx)}
								<div class="flex justify-center py-1">
									<span
										class="rounded-full border bg-background px-3 py-0.5 text-[11px] font-medium text-muted-foreground"
									>
										{formatDayDivider(article.created_at)}
									</span>
								</div>
							{/if}

							<div
								in:bubbleIn={{ isMe }}
								class="flex items-start gap-2.5 {isMe ? 'justify-end' : 'justify-start'}"
							>
								{#if !isMe}
									<UserAvatarHoverCard
										userId={sender?.id ?? article.created_by_id}
										name={senderName}
										{avatarHash}
										side="left"
									/>
								{/if}

								<div
									class="min-w-[140px] max-w-[85%] rounded-2xl border px-3.5 py-2.5 shadow-2xs sm:max-w-[76%] sm:px-4 {article.internal
										? 'border-amber-500/40 bg-amber-500/10 text-foreground'
										: isMe
											? 'rounded-tr-xs border-primary/25 bg-accent text-foreground'
											: 'rounded-tl-xs border-border bg-card text-foreground'}"
								>
									<div class="mb-1 flex flex-wrap items-center gap-2">
										<span class="text-xs font-bold {isMe ? 'text-accent-foreground' : 'text-foreground'}">
											{senderName}
										</span>
										{#if article.internal}
											<Badge
												variant="outline"
												class="h-4 gap-1 border-amber-500/50 px-1.5 text-[10px] text-amber-700 dark:text-amber-300"
											>
												<Lock class="size-2.5" />
												Internal
											</Badge>
										{/if}
									</div>

									{#if article.content_type?.includes('html')}
										<div class="prose prose-sm dark:prose-invert max-w-none break-words [overflow-wrap:anywhere] text-sm leading-relaxed">
											{@html sanitizeHtml(article.body)}
										</div>
									{:else}
										<p class="whitespace-pre-wrap break-words [overflow-wrap:anywhere] text-sm leading-relaxed">
											{article.body}
										</p>
									{/if}

									{#if article.attachments && article.attachments.length > 0}
										<div class="mt-2.5 space-y-2">
											{#each article.attachments as att (att.id)}
												{#if isImageAttachment(att)}
													{@const imgSrc = attachmentUrl(article.id, att, true)}
													<button
														type="button"
														onclick={() =>
															(lightboxImage = {
																url: attachmentUrl(article.id, att, false),
																filename: att.filename,
																size: att.size
															})}
														class="group/img relative block overflow-hidden rounded-xl border border-black/10 bg-black/5 text-left"
														title="Klik untuk memperbesar gambar"
													>
														<img
															src={imgSrc}
															alt={att.filename}
															loading="lazy"
															class="max-h-56 w-auto max-w-full rounded-xl object-cover transition-transform duration-200 group-hover/img:scale-[1.02]"
														/>
														<span
															class="absolute right-2 bottom-2 flex items-center gap-1 rounded-full bg-black/60 px-2 py-0.5 text-[10px] font-medium text-white opacity-0 transition-opacity group-hover/img:opacity-100"
														>
															<ZoomIn class="size-3" />
															Inspect
														</span>
													</button>
												{:else}
													<a
														href={attachmentUrl(article.id, att, false)}
														download={att.filename}
														class="flex items-center gap-2.5 rounded-xl border bg-background/80 px-3 py-2 text-xs transition-colors hover:border-primary/40 hover:bg-background"
													>
														<div class="flex size-8 shrink-0 items-center justify-center rounded-lg bg-primary/10 text-primary">
															<FileText class="size-4" />
														</div>
														<div class="min-w-0 flex-1">
															<p class="truncate font-medium text-foreground">{att.filename}</p>
															{#if att.size}
																<p class="text-[10px] text-muted-foreground">
																	{formatFileSize(att.size)}
																</p>
															{/if}
														</div>
														<Download class="size-4 shrink-0 text-muted-foreground" />
													</a>
												{/if}
											{/each}
										</div>
									{/if}

									<div class="mt-1 flex justify-end">
										<span class="text-[10px] text-muted-foreground">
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
									/>
								{/if}
							</div>
						{/each}
					{/if}
				</div>

				<!-- Compact Sticky Reply Composer -->
				<div
					class="sticky bottom-3 z-20 mt-auto rounded-xl border bg-card/95 p-3 shadow-lg shadow-black/[0.06] backdrop-blur-md"
				>
					{#if successMessage}
						<div
							transition:fly={{ y: 8, duration: 240, easing: cubicOut }}
							role="status"
							class="absolute inset-x-0 bottom-full mb-2.5 flex items-center justify-between gap-2 rounded-xl border border-emerald-500/35 bg-emerald-50/95 px-3.5 py-2.5 text-sm font-medium text-emerald-800 shadow-md shadow-emerald-900/5 backdrop-blur-md dark:bg-emerald-950/90 dark:text-emerald-200"
						>
							<div class="flex items-center gap-2">
								<CheckCircle2 class="size-4 shrink-0 text-emerald-600 dark:text-emerald-400" />
								<span>{successMessage}</span>
							</div>
							<button
								type="button"
								onclick={clearSuccess}
								aria-label="Tutup notifikasi"
								class="rounded-md p-1 text-emerald-700/70 transition-colors hover:bg-emerald-500/15 hover:text-emerald-900 dark:text-emerald-300/70"
							>
								<X class="size-3.5" />
							</button>
						</div>
					{/if}

					<form onsubmit={handleSendReply} class="space-y-2.5">
						<textarea
							bind:value={replyBody}
							rows="2"
							disabled={sendingReply}
							placeholder="Tulis Balasan"
							class="flex w-full resize-y rounded-lg border border-input bg-background px-3 py-2 text-sm shadow-2xs focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-ring"
						></textarea>

						{#if pendingAttachments.length > 0}
							<div class="flex flex-wrap gap-2 rounded-lg border bg-muted/30 p-2">
								{#each pendingAttachments as att (att.id)}
									<div
										class="flex items-center gap-2 rounded-lg border bg-background px-2 py-1 text-xs shadow-2xs"
									>
										{#if att.isImage && att.previewUrl}
											<img
												src={att.previewUrl}
												alt={att.filename}
												class="size-6 rounded object-cover"
											/>
										{:else}
											<FileText class="size-3.5 shrink-0 text-primary" />
										{/if}
										<div class="max-w-32">
											<p class="truncate font-medium">{att.filename}</p>
											<p class="text-[10px] text-muted-foreground">
												{formatFileSize(att.size)}
											</p>
										</div>
										<button
											type="button"
											onclick={() => removePendingAttachment(att.id)}
											class="rounded p-0.5 text-muted-foreground hover:bg-muted hover:text-destructive"
											aria-label="Hapus lampiran"
										>
											<X class="size-3.5" />
										</button>
									</div>
								{/each}
							</div>
						{/if}

						<input
							bind:this={fileInput}
							type="file"
							multiple
							accept={SAFE_FILE_ACCEPT}
							onchange={handleFilesSelected}
							class="hidden"
						/>

						<div class="flex flex-wrap items-center justify-between gap-2">
							<div class="flex flex-wrap items-center gap-2.5">
								<Button
									type="button"
									variant="outline"
									size="sm"
									disabled={sendingReply || pendingAttachments.length >= MAX_ATTACHMENTS_PER_MESSAGE}
									onclick={() => fileInput?.click()}
									class="h-8 text-xs"
								>
									<Paperclip class="mr-1.5 size-3.5 text-primary" />
									Lampirkan File
								</Button>

								{#if auth.isAgent}
									<label class="flex cursor-pointer items-center gap-1.5 text-xs text-muted-foreground">
										<input
											type="checkbox"
											bind:checked={isInternalNote}
											disabled={sendingReply}
											class="size-3.5 rounded border-input accent-primary"
										/>
										<span>Catatan Internal</span>
									</label>
								{/if}
							</div>

							<Button
								type="submit"
								size="sm"
								disabled={sendingReply || (!replyBody.trim() && pendingAttachments.length === 0)}
								class="h-8 px-3.5 text-xs"
							>
								<Send class="mr-1.5 size-3.5" />
								{sendingReply ? 'Mengirim...' : 'Kirim Balasan'}
							</Button>
						</div>
					</form>
				</div>
			</div>

			<!-- Right: Metadata, SLA, Properties & Rating (Sticky when container has 2-col width) -->
			<div
				class="space-y-6 @4xl:sticky @4xl:top-36 @4xl:max-h-[calc(100vh-10rem)] @4xl:self-start @4xl:overflow-y-auto @4xl:pr-1"
			>
				<Card.Root>
					<Card.Header>
						<Card.Title class="text-base">Informasi Tiket</Card.Title>
					</Card.Header>
					<Card.Content class="space-y-2.5 text-sm">
						<div class="flex justify-between">
							<span class="text-muted-foreground">Customer</span>
							<span class="font-medium">{ticket.customer ?? '-'}</span>
						</div>
						<div class="space-y-1.5">
							<div class="flex items-center justify-between gap-3">
								<span class="shrink-0 text-muted-foreground">Agent</span>
								{#if participatingAgents.length === 0}
									<span class="truncate font-medium text-muted-foreground">
										{i18n.locale === 'id' ? 'Belum ditugaskan' : 'Unassigned'}
									</span>
								{:else if participatingAgents.length === 1}
									<span class="truncate font-medium">
										{#if participatingAgents[0].id}
											<button
												type="button"
												onclick={() => goto(`/users/${participatingAgents[0].id}`)}
												class="cursor-pointer font-medium hover:text-primary hover:underline"
											>
												{participatingAgents[0].name}
											</button>
										{:else}
											{participatingAgents[0].name}
										{/if}
									</span>
								{:else}
									<button
										type="button"
										onclick={() => (agentsDropdownOpen = !agentsDropdownOpen)}
										class="inline-flex items-center gap-1 rounded-md border bg-muted/40 px-2 py-0.5 text-xs font-medium text-foreground transition-colors hover:border-primary/40 hover:bg-muted"
									>
										<span>
											{participatingAgents.length} {i18n.locale === 'id' ? 'agen' : 'agents'}
										</span>
										<ChevronDown
											class="size-3.5 text-muted-foreground transition-transform duration-200 {agentsDropdownOpen ? 'rotate-180' : ''}"
										/>
									</button>
								{/if}
							</div>

							{#if participatingAgents.length > 1 && agentsDropdownOpen}
								<div
									transition:slide={{ duration: 180, easing: cubicOut }}
									class="space-y-1 rounded-lg border bg-muted/25 p-2"
								>
									{#each participatingAgents as ag (ag.key)}
										<div class="flex items-center justify-between text-xs">
											{#if ag.id}
												<button
													type="button"
													onclick={() => goto(`/users/${ag.id}`)}
													class="cursor-pointer truncate font-medium text-foreground hover:text-primary hover:underline"
												>
													{ag.name}
												</button>
											{:else}
												<span class="truncate font-medium text-foreground">{ag.name}</span>
											{/if}
										</div>
									{/each}
								</div>
							{/if}
						</div>
						{#if auth.isAgent}
							<div class="flex justify-between">
								<span class="text-muted-foreground">Group</span>
								<span class="font-medium">{ticket.group ?? '-'}</span>
							</div>
						{/if}
						<div class="flex justify-between">
							<span class="text-muted-foreground">Dibuat</span>
							<span class="text-xs">{formatDate(ticket.created_at)}</span>
						</div>
					</Card.Content>
				</Card.Root>

				{#if auth.isAgent && slaDetail}
					<Card.Root>
						<Card.Header class="pb-2">
							<Card.Title class="flex items-center gap-2 text-base">
								<Clock class="size-4 text-blue-600" />
								<span>Waktu Pelayanan</span>
							</Card.Title>
						</Card.Header>
						<Card.Content class="space-y-2 text-sm">
							<div class="flex justify-between">
								<span class="text-muted-foreground">Status</span>
								<Badge variant={slaDetail.is_closed ? 'secondary' : 'default'}>
									{slaDetail.state_human}
								</Badge>
							</div>
							<div class="flex justify-between">
								<span class="text-muted-foreground">Durasi Pengerjaan</span>
								<span class="font-semibold">{slaDetail.duration_human}</span>
							</div>
							{#if slaDetail.first_response_human}
								<div class="flex justify-between">
									<span class="text-muted-foreground">Respon Pertama</span>
									<span>{slaDetail.first_response_human}</span>
								</div>
							{/if}
						</Card.Content>
					</Card.Root>
				{/if}

				{#if auth.isAgent}
					<Card.Root>
						<Card.Header>
							<Card.Title class="text-base">Ubah Status</Card.Title>
						</Card.Header>
						<Card.Content>
							<form onsubmit={handleUpdateProperties} class="space-y-3">
								<div class="space-y-1">
									<Label for="edit-state">Status</Label>
									<select
										id="edit-state"
										bind:value={editStateId}
										class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
									>
										{#each states as s (s.id)}
											<option value={String(s.id)}>{formatStateLabel(s.name)}</option>
										{/each}
									</select>
								</div>

								<div class="space-y-1">
									<Label for="edit-priority">Prioritas</Label>
									<select
										id="edit-priority"
										bind:value={editPriorityId}
										class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
									>
										{#each priorities as p (p.id)}
											<option value={String(p.id)}>{formatPriorityLabel(p.name)}</option>
										{/each}
									</select>
								</div>

								<div class="space-y-1">
									<Label for="edit-group">Group</Label>
									<select
										id="edit-group"
										bind:value={editGroupId}
										class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
									>
										{#each groups as g (g.id)}
											<option value={String(g.id)}>{g.name}</option>
										{/each}
									</select>
								</div>

								<Button type="submit" class="w-full" size="sm" disabled={updatingProps}>
									{updatingProps ? 'Menyimpan...' : 'Simpan Perubahan'}
								</Button>
							</form>
						</Card.Content>
					</Card.Root>
				{/if}

				{#if ratingDetail && (ratingDetail.can_rate || ratingDetail.has_rated)}
					<Card.Root>
						<Card.Header>
							<Card.Title class="flex items-center gap-2 text-base">
								<Star class="size-4 text-amber-500" />
								<span>Penilaian Layanan</span>
							</Card.Title>
						</Card.Header>
						<Card.Content>
							{#if ratingDetail.has_rated}
								<div class="space-y-2">
									{#each Object.values(ratingDetail.existing_ratings) as r (r.agent_id)}
										<div class="rounded-md bg-muted/50 p-3 text-sm">
											<div class="flex justify-between font-medium">
												<span>{r.agent_name}</span>
												<span class="text-amber-500">{r.rating} ★</span>
											</div>
											{#if r.comment}
												<p class="mt-1 text-xs text-muted-foreground">{r.comment}</p>
											{/if}
										</div>
									{/each}
								</div>
							{:else if ratingDetail.can_rate}
								<form onsubmit={handleSubmitRating} class="space-y-3">
									{#if ratingWarning}
										<div
											transition:fade={{ duration: 150 }}
											role="alert"
											class="flex items-start gap-2 rounded-xl border border-amber-500/35 bg-amber-500/10 px-3 py-2.5 text-xs font-medium text-amber-900 dark:text-amber-200"
										>
											<AlertCircle class="mt-0.5 size-3.5 shrink-0 text-amber-600 dark:text-amber-400" />
											<span>{ratingWarning}</span>
										</div>
									{/if}

									{#each ratingDetail.participating_agents as agent (agent.id)}
										{@const selectedStar = draftRatings[agent.id]?.rating ?? 0}
										{@const activeStar = hoverRatings[agent.id] || selectedStar}
										{@const missingStar = Boolean(ratingWarning && selectedStar < 1)}
										<div
											class="space-y-2 rounded-xl border p-3 transition-colors {missingStar
												? 'border-amber-500/60 bg-amber-500/10'
												: ''}"
										>
											<div class="flex items-center justify-between gap-2">
												<span class="text-sm font-medium">
													{agent.fullname || agent.firstname}
												</span>
												{#if selectedStar > 0}
													<span class="text-xs font-semibold text-amber-600">
														{selectedStar} / 5 ★
													</span>
												{:else}
													<span class="text-[11px] text-muted-foreground">Belum dipilih</span>
												{/if}
											</div>
											<div
												class="flex gap-1"
												role="group"
												aria-label="Penilaian bintang untuk {agent.fullname || agent.firstname}"
												onmouseleave={() => {
													hoverRatings[agent.id] = 0;
												}}
											>
												{#each [1, 2, 3, 4, 5] as star (star)}
													<button
														type="button"
														aria-label="{star} bintang"
														onmouseenter={() => {
															hoverRatings[agent.id] = star;
														}}
														onclick={() => {
															if (!draftRatings[agent.id]) {
																draftRatings[agent.id] = { rating: star, comment: '' };
															} else {
																draftRatings[agent.id].rating = star;
															}
															if (
																ratingWarning &&
																ratingDetail?.participating_agents.every(
																	(ag) => (draftRatings[ag.id]?.rating ?? 0) >= 1
																)
															) {
																ratingWarning = null;
															}
														}}
														class="rounded-md p-1 transition-transform hover:scale-110 hover:bg-muted focus-visible:ring-2 focus-visible:ring-primary/30 focus-visible:outline-none"
													>
														<Star
															class="size-5 transition-colors {star <= activeStar
																? 'fill-amber-400 text-amber-500'
																: 'text-muted-foreground/45 hover:text-amber-400'}"
														/>
													</button>
												{/each}
											</div>
											<Input
												type="text"
												placeholder="Komentar (opsional)..."
												value={draftRatings[agent.id]?.comment ?? ''}
												oninput={(e) => {
													const val = e.currentTarget.value;
													if (!draftRatings[agent.id]) {
														draftRatings[agent.id] = { rating: 0, comment: val };
													} else {
														draftRatings[agent.id].comment = val;
													}
												}}
											/>
										</div>
									{/each}
									<Button type="submit" size="sm" class="w-full" disabled={submittingRating}>
										{submittingRating ? 'Mengirim...' : 'Kirim Rating'}
									</Button>
								</form>
							{/if}
						</Card.Content>
					</Card.Root>
				{/if}
			</div>
		</div>
	{/if}
</div>

{#if lightboxImage}
	<div
		transition:fade={{ duration: 180 }}
		class="fixed inset-0 z-50 flex flex-col items-center justify-center bg-black/85 p-4 backdrop-blur-xs"
		role="dialog"
		aria-modal="true"
	>
		<div class="mb-3 flex w-full max-w-5xl items-center justify-between gap-3 text-white">
			<div class="min-w-0">
				<p class="truncate text-sm font-semibold">{lightboxImage.filename}</p>
				{#if lightboxImage.size}
					<p class="text-xs text-white/70">{formatFileSize(lightboxImage.size)}</p>
				{/if}
			</div>
			<div class="flex items-center gap-2">
				<a
					href={lightboxImage.url}
					download={lightboxImage.filename}
					class="inline-flex items-center gap-1.5 rounded-lg bg-primary px-3 py-1.5 text-xs font-semibold text-white hover:bg-brand-hover"
				>
					<Download class="size-3.5" />
					Download
				</a>
				<button
					type="button"
					onclick={() => (lightboxImage = null)}
					class="rounded-lg bg-white/10 p-2 text-white hover:bg-white/20"
					aria-label="Tutup preview"
				>
					<X class="size-4" />
				</button>
			</div>
		</div>

		<button
			type="button"
			onclick={() => (lightboxImage = null)}
			class="flex max-h-[82vh] max-w-5xl cursor-zoom-out items-center justify-center"
		>
			<img
				src={lightboxImage.url}
				alt={lightboxImage.filename}
				class="max-h-[82vh] max-w-full rounded-xl object-contain shadow-2xl"
			/>
		</button>
	</div>
{/if}
