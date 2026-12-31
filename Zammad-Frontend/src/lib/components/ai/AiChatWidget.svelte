<script lang="ts">
	import { onMount, tick } from 'svelte';
	import { scale, type TransitionConfig } from 'svelte/transition';
	import { cubicInOut, cubicOut } from 'svelte/easing';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { sanitizeHtml } from '#lib/utils/sanitize.js';
	import {
		Bot,
		MessageSquareText,
		Plus,
		Maximize2,
		Minimize2,
		X,
		Send,
		Sparkles,
		GripVertical,
		Settings2,
		AlertCircle,
		ShieldCheck,
		CheckCircle2,
		Ban,
		ArrowUpRight,
		LoaderCircle
	} from '@lucide/svelte';

	interface WidgetConfig {
		enabled: boolean;
		configured: boolean;
		bot_name: string;
		greeting: string;
		is_staff: boolean;
		enable_actions?: boolean;
	}

	interface PendingActionDetail {
		label: string;
		value: string;
	}

	interface PendingAction {
		id: string;
		action_type: string;
		title: string;
		confirm_label: string;
		details: PendingActionDetail[];
		state?: 'pending' | 'executing' | 'confirmed' | 'cancelled' | 'failed';
		resultTicketId?: number;
		resultTicketNumber?: string;
		errorText?: string;
	}

	interface ChatMessage {
		id: string;
		role: 'user' | 'assistant';
		content: string;
		error?: boolean;
		pendingAction?: PendingAction;
	}

	const POS_STORAGE_KEY = 'brisk_ai_fab_pos_v1';
	const FAB_SIZE = 54;
	const EDGE_MARGIN = 16;

	let widgetConfig = $state<WidgetConfig | null>(null);
	let open = $state(false);
	let expanded = $state(false);
	let input = $state('');
	let sending = $state(false);
	let messages = $state<ChatMessage[]>([]);
	let scrollEl: HTMLDivElement | undefined = $state();

	// Draggable floating button position (null = default bottom-right above PoweredByZammad)
	let pos = $state<{ x: number; y: number } | null>(null);
	let dragging = $state(false);
	let dragMoved = false;
	let dragStart = { pointerX: 0, pointerY: 0, originX: 0, originY: 0 };

	const staffQuickPrompts = [
		'Ringkas kondisi tiket saat ini',
		'Ada tiket baru atau aktif?',
		'Cari tiket berstatus closed'
	];
	const customerQuickPrompts = [
		'Bagaimana status tiket saya?',
		'Bantu buatkan tiket keluhan baru',
		'Cara memberi rating petugas'
	];

	const quickPrompts = $derived(auth.isAgent ? staffQuickPrompts : customerQuickPrompts);

	function clampPos(x: number, y: number): { x: number; y: number } {
		if (typeof window === 'undefined') return { x, y };
		const maxX = Math.max(EDGE_MARGIN, window.innerWidth - FAB_SIZE - EDGE_MARGIN);
		const maxY = Math.max(EDGE_MARGIN, window.innerHeight - FAB_SIZE - EDGE_MARGIN);
		return {
			x: Math.min(Math.max(EDGE_MARGIN, Math.round(x)), maxX),
			y: Math.min(Math.max(EDGE_MARGIN, Math.round(y)), maxY)
		};
	}

	function defaultPos(): { x: number; y: number } {
		if (typeof window === 'undefined') return { x: 24, y: 24 };
		return clampPos(window.innerWidth - FAB_SIZE - 20, window.innerHeight - FAB_SIZE - 56);
	}

	const activePos = $derived(pos ?? defaultPos());

	// Position chat panel smartly based on which screen quadrant the FAB is in
	const panelOrigin = $derived.by(() => {
		if (typeof window === 'undefined') return 'bottom right';
		const openLeft = activePos.x + FAB_SIZE / 2 > window.innerWidth / 2;
		const openAbove = activePos.y + FAB_SIZE / 2 > window.innerHeight / 2;
		return `${openAbove ? 'bottom' : 'top'} ${openLeft ? 'right' : 'left'}`;
	});

	const panelStyle = $derived.by(() => {
		if (typeof window === 'undefined') return '';
		const vw = window.innerWidth;
		const vh = window.innerHeight;
		const w = expanded ? Math.min(540, vw - 24) : Math.min(380, vw - 24);
		const h = expanded ? Math.min(650, vh - 96) : Math.min(520, vh - 96);

		const openLeft = activePos.x + FAB_SIZE / 2 > vw / 2;
		const openAbove = activePos.y + FAB_SIZE / 2 > vh / 2;

		let left = openLeft ? activePos.x + FAB_SIZE - w : activePos.x;
		left = Math.min(Math.max(12, left), vw - w - 12);

		let top = openAbove ? activePos.y - h - 12 : activePos.y + FAB_SIZE + 12;
		top = Math.min(Math.max(12, top), vh - h - 12);

		return `left: ${Math.round(left)}px; top: ${Math.round(top)}px; width: ${Math.round(w)}px; height: ${Math.round(h)}px; transform-origin: ${panelOrigin};`;
	});

	function chatPanelIn(
		_node: Element,
		{ duration = 300 }: { duration?: number } = {}
	): TransitionConfig {
		return {
			duration,
			easing: cubicOut,
			css: (t, u) =>
				`opacity: ${t}; transform: translate3d(0, ${(u * 14).toFixed(1)}px, 0) scale(${(0.88 + t * 0.12).toFixed(4)});`
		};
	}

	function chatPanelOut(
		_node: Element,
		{ duration = 220 }: { duration?: number } = {}
	): TransitionConfig {
		return {
			duration,
			easing: cubicInOut,
			css: (t, u) =>
				`opacity: ${t}; transform: translate3d(0, ${(u * 10).toFixed(1)}px, 0) scale(${(0.9 + t * 0.1).toFixed(4)}); pointer-events: none;`
		};
	}

	function handlePointerDown(event: PointerEvent) {
		if (event.button !== 0) return;
		const target = event.currentTarget as HTMLElement;
		const current = activePos;
		dragStart = {
			pointerX: event.clientX,
			pointerY: event.clientY,
			originX: current.x,
			originY: current.y
		};
		dragMoved = false;
		dragging = true;
		target.setPointerCapture(event.pointerId);
	}

	function handlePointerMove(event: PointerEvent) {
		if (!dragging) return;
		const dx = event.clientX - dragStart.pointerX;
		const dy = event.clientY - dragStart.pointerY;
		if (!dragMoved && Math.hypot(dx, dy) > 6) {
			dragMoved = true;
		}
		if (dragMoved) {
			pos = clampPos(dragStart.originX + dx, dragStart.originY + dy);
		}
	}

	function handlePointerUp(event: PointerEvent) {
		if (!dragging) return;
		const target = event.currentTarget as HTMLElement;
		if (target.hasPointerCapture(event.pointerId)) {
			target.releasePointerCapture(event.pointerId);
		}
		dragging = false;

		if (dragMoved && pos) {
			try {
				localStorage.setItem(POS_STORAGE_KEY, JSON.stringify(pos));
			} catch {
				// Ignore storage errors
			}
		} else {
			open = !open;
			if (open && messages.length === 0) {
				seedGreeting();
			}
		}
	}

	function seedGreeting() {
		const greeting =
			widgetConfig?.greeting ||
			'Halo! Ada yang bisa saya bantu seputar tiket atau tindakan operasional hari ini?';
		messages = [
			{
				id: `greet-${Date.now()}`,
				role: 'assistant',
				content: greeting
			}
		];
	}

	function startNewChat() {
		seedGreeting();
		input = '';
	}

	async function scrollToBottom() {
		await tick();
		if (scrollEl) {
			scrollEl.scrollTo({ top: scrollEl.scrollHeight, behavior: 'smooth' });
		}
	}

	async function loadConfig() {
		try {
			const res = await api.get<WidgetConfig>('/api/v1/ai_chat/config');
			widgetConfig = res;
			if (open && messages.length === 0) {
				seedGreeting();
			}
		} catch {
			widgetConfig = null;
		}
	}

	async function sendMessage(preset?: string) {
		const text = (preset ?? input).trim();
		if (!text || sending) return;

		if (!preset) input = '';

		const userMsg: ChatMessage = {
			id: `u-${Date.now()}`,
			role: 'user',
			content: text
		};
		messages = [...messages, userMsg];
		await scrollToBottom();

		sending = true;
		try {
			const history = messages
				.filter((m) => !m.error)
				.map((m) => ({ role: m.role, content: m.content }));

			const res = await api.post<{
				reply: string;
				pending_action?: Omit<PendingAction, 'state'> | null;
			}>('/api/v1/ai_chat', {
				messages: history
			});

			messages = [
				...messages,
				{
					id: `a-${Date.now()}`,
					role: 'assistant',
					content: res.reply,
					pendingAction: res.pending_action
						? { ...res.pending_action, state: 'pending' }
						: undefined
				}
			];
		} catch (err) {
			const msg =
				err instanceof ApiError
					? err.message
					: 'Gagal menghubungi Asisten AI. Silakan coba beberapa saat lagi.';
			messages = [
				...messages,
				{
					id: `e-${Date.now()}`,
					role: 'assistant',
					content: msg,
					error: true
				}
			];
		} finally {
			sending = false;
			await scrollToBottom();
		}
	}

	async function confirmPendingAction(msgId: string) {
		const targetMsg = messages.find((m) => m.id === msgId);
		if (!targetMsg?.pendingAction || targetMsg.pendingAction.state !== 'pending') return;

		const actionId = targetMsg.pendingAction.id;
		targetMsg.pendingAction.state = 'executing';

		try {
			const res = await api.post<{
				reply: string;
				ticket_id?: number;
				ticket_number?: string;
			}>('/api/v1/ai_chat/confirm_action', {
				action_id: actionId
			});

			targetMsg.pendingAction.state = 'confirmed';
			targetMsg.pendingAction.resultTicketId = res.ticket_id;
			targetMsg.pendingAction.resultTicketNumber = res.ticket_number;

			messages = [
				...messages,
				{
					id: `ok-${Date.now()}`,
					role: 'assistant',
					content: res.reply
				}
			];

			if (typeof window !== 'undefined') {
				window.dispatchEvent(
					new CustomEvent('brisk:ticket-updated', {
						detail: { ticketId: res.ticket_id, ticketNumber: res.ticket_number }
					})
				);
			}
		} catch (err) {
			const errText =
				err instanceof ApiError ? err.message : 'Gagal menjalankan tindakan pada tiket.';
			targetMsg.pendingAction.state = 'failed';
			targetMsg.pendingAction.errorText = errText;
			messages = [
				...messages,
				{
					id: `err-${Date.now()}`,
					role: 'assistant',
					content: errText,
					error: true
				}
			];
		} finally {
			await scrollToBottom();
		}
	}

	async function cancelPendingAction(msgId: string) {
		const targetMsg = messages.find((m) => m.id === msgId);
		if (!targetMsg?.pendingAction || targetMsg.pendingAction.state !== 'pending') return;

		const actionId = targetMsg.pendingAction.id;
		targetMsg.pendingAction.state = 'cancelled';

		try {
			await api.post('/api/v1/ai_chat/cancel_action', { action_id: actionId });
		} catch {
			// Best-effort cache cleanup
		}

		messages = [
			...messages,
			{
				id: `cancel-${Date.now()}`,
				role: 'assistant',
				content: 'Tindakan dibatalkan. Tidak ada perubahan yang dilakukan.'
			}
		];
		await scrollToBottom();
	}

	function handleKeydown(event: KeyboardEvent) {
		if (event.key === 'Enter' && !event.shiftKey) {
			event.preventDefault();
			void sendMessage();
		}
	}

	function escapeHtml(raw: string): string {
		return raw
			.replaceAll('&', '&amp;')
			.replaceAll('<', '&lt;')
			.replaceAll('>', '&gt;')
			.replaceAll('"', '&quot;')
			.replaceAll("'", '&#39;');
	}

	function formatMessageHtml(raw: string): string {
		let html = escapeHtml(raw);
		// Inline code
		html = html.replace(
			/`([^`]+)`/g,
			'<code class="rounded bg-muted px-1 py-0.5 font-mono text-[11px]">$1</code>'
		);
		// Bold
		html = html.replace(/\*\*([^*]+)\*\*/g, '<strong class="font-semibold">$1</strong>');
		// Italic
		html = html.replace(/(^|[\s(])\*([^*]+)\*/g, '$1<em>$2</em>');
		// Highlight ticket numbers like #14005
		html = html.replace(
			/(^|[\s(])#(\d{3,})/g,
			'$1<span class="inline-flex items-center rounded bg-accent px-1 font-mono text-[11px] font-semibold text-accent-foreground">#$2</span>'
		);
		// Line breaks
		html = html.replace(/\n/g, '<br />');
		return sanitizeHtml(html);
	}

	// Listen for config updates fired from /settings/ai-assistant
	function handleConfigUpdated() {
		void loadConfig();
	}

	onMount(() => {
		try {
			const raw = localStorage.getItem(POS_STORAGE_KEY);
			if (raw) {
				const parsed = JSON.parse(raw) as { x?: number; y?: number };
				if (typeof parsed.x === 'number' && typeof parsed.y === 'number') {
					pos = clampPos(parsed.x, parsed.y);
				}
			}
		} catch {
			// Ignore invalid cache
		}
		if (!pos) pos = defaultPos();

		const handleResize = () => {
			if (pos) pos = clampPos(pos.x, pos.y);
		};

		window.addEventListener('resize', handleResize);
		window.addEventListener('brisk:ai-config-updated', handleConfigUpdated);
		void loadConfig();

		return () => {
			window.removeEventListener('resize', handleResize);
			window.removeEventListener('brisk:ai-config-updated', handleConfigUpdated);
		};
	});
</script>

{#if widgetConfig?.enabled}
	<!-- Chat Popup Window -->
	{#if open}
		<div
			in:chatPanelIn
			out:chatPanelOut
			style={panelStyle}
			role="dialog"
			aria-label={widgetConfig.bot_name}
			class="fixed z-40 flex flex-col overflow-hidden rounded-2xl border border-border bg-card text-card-foreground shadow-2xl shadow-black/20 transition-[width,height,left,top] duration-250 ease-out"
		>
			<!-- Header -->
			<div class="flex shrink-0 items-center justify-between gap-2 bg-primary px-3.5 py-2.5 text-primary-foreground">
				<div class="flex min-w-0 items-center gap-2.5">
					<div class="flex size-8.5 shrink-0 items-center justify-center rounded-full bg-white/18 backdrop-blur-xs">
						<Bot class="size-4.5" />
					</div>
					<div class="min-w-0">
						<div class="truncate text-sm font-bold leading-tight">{widgetConfig.bot_name}</div>
						<div class="flex items-center gap-1.5 text-[11px] opacity-90">
							<span class="size-1.5 rounded-full {widgetConfig.configured ? 'bg-emerald-300' : 'bg-amber-300'}"></span>
							<span class="truncate">
								{#if !widgetConfig.configured}
									Menunggu konfigurasi API
								{:else if widgetConfig.enable_actions !== false}
									Online • Agent Co-Pilot Aktif
								{:else}
									Online • Siap membantu
								{/if}
							</span>
						</div>
					</div>
				</div>

				<div class="flex shrink-0 items-center gap-0.5">
					<button
						type="button"
						onclick={startNewChat}
						title="Percakapan baru"
						aria-label="Percakapan baru"
						class="flex size-7.5 items-center justify-center rounded-lg transition-colors hover:bg-white/20"
					>
						<Plus class="size-4" />
					</button>
					<button
						type="button"
						onclick={() => (expanded = !expanded)}
						title={expanded ? 'Perkecil jendela' : 'Perbesar jendela'}
						aria-label={expanded ? 'Perkecil jendela' : 'Perbesar jendela'}
						class="flex size-7.5 items-center justify-center rounded-lg transition-colors hover:bg-white/20"
					>
						{#if expanded}
							<Minimize2 class="size-3.5" />
						{:else}
							<Maximize2 class="size-3.5" />
						{/if}
					</button>
					<button
						type="button"
						onclick={() => (open = false)}
						title="Tutup chat"
						aria-label="Tutup chat"
						class="flex size-7.5 items-center justify-center rounded-lg transition-colors hover:bg-white/20"
					>
						<X class="size-4" />
					</button>
				</div>
			</div>

			<!-- Messages Area -->
			<div bind:this={scrollEl} class="flex-1 space-y-3 overflow-y-auto bg-background/60 p-3.5">
				{#if !widgetConfig.configured}
					<div class="flex items-start gap-2 rounded-xl border border-amber-500/35 bg-amber-500/10 p-3 text-xs text-amber-800 dark:text-amber-200">
						<AlertCircle class="mt-0.5 size-4 shrink-0 text-amber-600 dark:text-amber-400" />
						<div class="space-y-1.5">
							<p class="font-semibold">API AI belum dikonfigurasi</p>
							<p class="opacity-90">
								{#if auth.isAdmin}
									Atur API Key dan model (Google AI Studio / 9router / OpenAI) di menu pengaturan.
								{:else}
									Silakan hubungi Administrator untuk mengaktifkan layanan AI ini.
								{/if}
							</p>
							{#if auth.isAdmin}
								<a
									href="/settings/ai-assistant"
									onclick={() => (open = false)}
									class="inline-flex items-center gap-1 rounded-md bg-amber-500/20 px-2 py-1 font-semibold hover:bg-amber-500/30"
								>
									<Settings2 class="size-3" />
									Buka Pengaturan AI
								</a>
							{/if}
						</div>
					</div>
				{/if}

				{#each messages as msg (msg.id)}
					<div class="flex items-start gap-2 {msg.role === 'user' ? 'justify-end' : 'justify-start'}">
						{#if msg.role === 'assistant'}
							<div class="flex size-6.5 shrink-0 items-center justify-center rounded-full border border-border bg-card text-primary">
								<Sparkles class="size-3.5" />
							</div>
						{/if}

						<div class="max-w-[85%] space-y-2">
							<div
								class="rounded-2xl px-3 py-2 text-[13px] leading-relaxed shadow-2xs {msg.role ===
								'user'
									? 'rounded-tr-xs bg-primary text-primary-foreground'
									: msg.error
										? 'rounded-tl-xs border border-destructive/30 bg-destructive/10 text-destructive'
										: 'rounded-tl-xs border border-border bg-card text-foreground'}"
							>
								{#if msg.role === 'assistant'}
									<div class="break-words">{@html formatMessageHtml(msg.content)}</div>
								{:else}
									<p class="whitespace-pre-wrap break-words">{msg.content}</p>
								{/if}
							</div>

							<!-- Human-in-the-Loop Action Confirmation Card -->
							{#if msg.pendingAction}
								{@const act = msg.pendingAction}
								<div class="overflow-hidden rounded-xl border border-border bg-card text-xs shadow-sm">
									<div class="flex items-center justify-between gap-2 border-b border-border bg-muted/50 px-3 py-2">
										<div class="flex min-w-0 items-center gap-1.5 font-semibold text-foreground">
											<ShieldCheck class="size-3.5 shrink-0 text-primary" />
											<span class="truncate">{act.title}</span>
										</div>
										{#if act.state === 'confirmed'}
											<span class="inline-flex shrink-0 items-center gap-1 rounded-full bg-emerald-500/15 px-2 py-0.5 text-[10px] font-semibold text-emerald-700 dark:text-emerald-300">
												<CheckCircle2 class="size-3" />
												Selesai
											</span>
										{:else if act.state === 'cancelled'}
											<span class="inline-flex shrink-0 items-center gap-1 rounded-full bg-muted px-2 py-0.5 text-[10px] font-medium text-muted-foreground">
												<Ban class="size-3" />
												Dibatalkan
											</span>
										{:else if act.state === 'failed'}
											<span class="inline-flex shrink-0 items-center gap-1 rounded-full bg-destructive/15 px-2 py-0.5 text-[10px] font-semibold text-destructive">
												Gagal
											</span>
										{:else}
											<span class="shrink-0 rounded-full bg-amber-500/15 px-2 py-0.5 text-[10px] font-semibold text-amber-700 dark:text-amber-300">
												Konfirmasi
											</span>
										{/if}
									</div>

									<div class="space-y-1.5 px-3 py-2.5">
										{#each act.details as row (row.label)}
											<div class="flex flex-col gap-0.5">
												<span class="text-[10px] font-medium tracking-wide text-muted-foreground uppercase">
													{row.label}
												</span>
												<span class="break-words font-medium text-foreground">{row.value}</span>
											</div>
										{/each}
									</div>

									{#if act.state === 'pending' || act.state === 'executing'}
										<div class="flex items-center gap-2 border-t border-border bg-muted/25 px-3 py-2">
											<button
												type="button"
												disabled={act.state === 'executing'}
												onclick={() => confirmPendingAction(msg.id)}
												class="inline-flex flex-1 items-center justify-center gap-1.5 rounded-lg bg-primary px-2.5 py-1.5 text-xs font-semibold text-primary-foreground shadow-2xs transition-colors hover:bg-brand-hover disabled:opacity-60"
											>
												{#if act.state === 'executing'}
													<LoaderCircle class="size-3.5 animate-spin" />
													<span>Memproses...</span>
												{:else}
													<CheckCircle2 class="size-3.5" />
													<span>{act.confirm_label}</span>
												{/if}
											</button>
											<button
												type="button"
												disabled={act.state === 'executing'}
												onclick={() => cancelPendingAction(msg.id)}
												class="inline-flex items-center justify-center rounded-lg border border-border bg-card px-2.5 py-1.5 text-xs font-medium text-muted-foreground transition-colors hover:bg-muted hover:text-foreground disabled:opacity-50"
											>
												Batal
											</button>
										</div>
									{:else if act.state === 'confirmed' && act.resultTicketId}
										<div class="border-t border-border bg-emerald-500/5 px-3 py-2">
											<a
												href="/tickets/{act.resultTicketId}"
												class="inline-flex items-center gap-1 text-xs font-semibold text-primary hover:underline"
											>
												<span>Buka Tiket #{act.resultTicketNumber ?? act.resultTicketId}</span>
												<ArrowUpRight class="size-3.5" />
											</a>
										</div>
									{/if}
								</div>
							{/if}
						</div>
					</div>
				{/each}

				{#if sending}
					<div class="flex items-start gap-2">
						<div class="flex size-6.5 shrink-0 items-center justify-center rounded-full border border-border bg-card text-primary">
							<Sparkles class="size-3.5" />
						</div>
						<div class="flex items-center gap-1 rounded-2xl rounded-tl-xs border border-border bg-card px-3.5 py-2.5">
							<span class="size-1.5 animate-bounce rounded-full bg-muted-foreground [animation-delay:-0.3s]"></span>
							<span class="size-1.5 animate-bounce rounded-full bg-muted-foreground [animation-delay:-0.15s]"></span>
							<span class="size-1.5 animate-bounce rounded-full bg-muted-foreground"></span>
						</div>
					</div>
				{/if}

				{#if messages.length <= 1 && !sending && widgetConfig.configured}
					<div class="flex flex-wrap gap-1.5 pt-1 pl-8">
						{#each quickPrompts as prompt (prompt)}
							<button
								type="button"
								onclick={() => sendMessage(prompt)}
								class="rounded-full border border-border bg-card px-2.5 py-1 text-[11px] font-medium text-foreground/85 transition-colors hover:border-primary/50 hover:bg-accent hover:text-accent-foreground"
							>
								{prompt}
							</button>
						{/each}
					</div>
				{/if}
			</div>

			<!-- Input Footer -->
			<form
				onsubmit={(e) => {
					e.preventDefault();
					void sendMessage();
				}}
				class="flex shrink-0 items-end gap-2 border-t border-border bg-card p-2.5"
			>
				<textarea
					bind:value={input}
					onkeydown={handleKeydown}
					rows="1"
					disabled={sending}
					placeholder={auth.isAgent
						? 'Tanya atau perintah (cth: tutup tiket #14005)...'
						: 'Tulis pertanyaan atau laporan Anda...'}
					class="max-h-24 min-h-9 flex-1 resize-none rounded-xl border border-input bg-background px-3 py-2 text-[13px] text-foreground placeholder:text-muted-foreground focus-visible:border-primary focus-visible:ring-2 focus-visible:ring-primary/20 focus-visible:outline-none"
				></textarea>
				<button
					type="submit"
					disabled={sending || !input.trim()}
					aria-label="Kirim pesan"
					class="flex size-9 shrink-0 items-center justify-center rounded-xl bg-primary text-primary-foreground shadow-xs transition-all hover:bg-brand-hover disabled:cursor-not-allowed disabled:opacity-45"
				>
					<Send class="size-4" />
				</button>
			</form>
		</div>
	{/if}

	<!-- Draggable Floating Action Button -->
	<button
		type="button"
		style="left: {activePos.x}px; top: {activePos.y}px; width: {FAB_SIZE}px; height: {FAB_SIZE}px;"
		onpointerdown={handlePointerDown}
		onpointermove={handlePointerMove}
		onpointerup={handlePointerUp}
		onpointercancel={handlePointerUp}
		title="{widgetConfig.bot_name} (klik untuk buka, seret untuk geser)"
		aria-label="Buka {widgetConfig.bot_name}"
		aria-expanded={open}
		transition:scale={{ start: 0.7, duration: 220, easing: cubicOut }}
		class="group fixed z-40 flex touch-none items-center justify-center rounded-full bg-primary text-primary-foreground shadow-xl shadow-black/25 ring-2 ring-background transition-shadow duration-200 select-none hover:shadow-2xl {dragging
			? 'cursor-grabbing'
			: 'cursor-grab'}"
	>
		<span
			class="relative flex size-6 items-center justify-center"
			aria-hidden="true"
		>
			<span
				class="absolute inset-0 flex items-center justify-center transition-all duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] {open
					? 'scale-100 rotate-0 opacity-100'
					: 'scale-0 -rotate-90 opacity-0'}"
			>
				<X class="size-5.5" />
			</span>
			<span
				class="absolute inset-0 flex items-center justify-center transition-all duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] {open
					? 'scale-0 rotate-90 opacity-0'
					: 'scale-100 rotate-0 opacity-100'}"
			>
				<MessageSquareText class="size-5.5" />
			</span>
		</span>

		<!-- Tiny drag hint dot on hover -->
		{#if !open}
			<span
				class="pointer-events-none absolute -top-1 -left-1 flex size-4 items-center justify-center rounded-full border border-border bg-card text-muted-foreground opacity-0 shadow-xs transition-opacity group-hover:opacity-100"
				aria-hidden="true"
			>
				<GripVertical class="size-2.5" />
			</span>
			{#if widgetConfig.configured}
				<span
					class="pointer-events-none absolute right-0.5 bottom-0.5 size-3 rounded-full border-2 border-primary bg-emerald-400"
					aria-hidden="true"
				></span>
			{/if}
		{/if}
	</button>
{/if}
