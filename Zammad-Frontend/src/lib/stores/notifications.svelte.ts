import { api } from '#lib/api/client.js';
import { auth } from '#lib/stores/auth.svelte.js';

export type NotificationVariant = 'ticket' | 'reply' | 'closed';

export interface NotificationToast {
	id: string;
	ticketId: number;
	ticketNumber: string;
	title: string;
	message: string;
	variant: NotificationVariant;
}

interface PolledTicket {
	id: number;
	number: string;
	title: string;
	state?: string;
	created_by_id?: number;
	updated_by_id?: number;
	updated_at: string;
	article_count?: number;
	last_contact_agent_at?: string | null;
	last_contact_customer_at?: string | null;
}

interface TicketSnapshot {
	state: string;
	updated_at: string;
	article_count: number;
	last_contact_agent_at: string | null;
	last_contact_customer_at: string | null;
}

class NotificationState {
	toasts = $state<NotificationToast[]>([]);
	soundEnabled = $state(true);

	private snapshots = new Map<number, TicketSnapshot>();
	private initialized = false;
	private pollTimer: ReturnType<typeof setInterval> | null = null;
	private audioCtx: AudioContext | null = null;
	private audioUnlocked = false;

	constructor() {
		if (typeof localStorage !== 'undefined') {
			const saved = localStorage.getItem('brisk_sound_enabled');
			if (saved !== null) this.soundEnabled = saved === 'true';
		}
	}

	toggleSound() {
		this.soundEnabled = !this.soundEnabled;
		if (typeof localStorage !== 'undefined') {
			localStorage.setItem('brisk_sound_enabled', String(this.soundEnabled));
		}
		if (this.soundEnabled) {
			this.playChime();
		}
	}

	private unlockAudio = () => {
		if (this.audioUnlocked || typeof window === 'undefined') return;
		try {
			const Ctx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
			if (!Ctx) return;
			if (!this.audioCtx) this.audioCtx = new Ctx();
			if (this.audioCtx.state === 'suspended') {
				void this.audioCtx.resume();
			}
			this.audioUnlocked = true;
		} catch {
			// Ignore audio context restriction
		}
	};

	playChime() {
		if (!this.soundEnabled || typeof window === 'undefined') return;
		try {
			const Ctx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
			if (!Ctx) return;
			if (!this.audioCtx) this.audioCtx = new Ctx();
			const ctx = this.audioCtx;
			if (ctx.state === 'suspended') {
				void ctx.resume();
			}

			const now = ctx.currentTime;
			// Clean 2-note chime: E5 (659.25 Hz) -> A5 (880 Hz)
			const notes = [
				{ freq: 659.25, start: 0, dur: 0.14 },
				{ freq: 880, start: 0.11, dur: 0.24 }
			];

			for (const n of notes) {
				const osc = ctx.createOscillator();
				const gain = ctx.createGain();
				osc.type = 'sine';
				osc.frequency.setValueAtTime(n.freq, now + n.start);

				gain.gain.setValueAtTime(0.001, now + n.start);
				gain.gain.exponentialRampToValueAtTime(0.16, now + n.start + 0.02);
				gain.gain.exponentialRampToValueAtTime(0.001, now + n.start + n.dur);

				osc.connect(gain);
				gain.connect(ctx.destination);
				osc.start(now + n.start);
				osc.stop(now + n.start + n.dur + 0.02);
			}
		} catch {
			// Ignore if blocked by browser
		}
	}

	pushToast(toast: Omit<NotificationToast, 'id'>) {
		const id = `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`;
		this.toasts = [{ ...toast, id }, ...this.toasts].slice(0, 4);
		this.playChime();

		setTimeout(() => {
			this.dismiss(id);
		}, 6500);
	}

	dismiss(id: string) {
		this.toasts = this.toasts.filter((t) => t.id !== id);
	}

	private async pollTickets() {
		if (!auth.isAuthenticated || !auth.user) return;

		try {
			const list = await api.get<PolledTicket[]>(
				'/api/v1/tickets?expand=true&sort_by=updated_at&order_by=desc&per_page=20'
			);
			if (!Array.isArray(list)) return;

			const currentUserId = auth.user.id;
			const isStaff = auth.isAgent;

			if (!this.initialized) {
				for (const t of list) {
					this.snapshots.set(t.id, {
						state: (t.state ?? '').toLowerCase(),
						updated_at: t.updated_at,
						article_count: t.article_count ?? 0,
						last_contact_agent_at: t.last_contact_agent_at ?? null,
						last_contact_customer_at: t.last_contact_customer_at ?? null
					});
				}
				this.initialized = true;
				return;
			}

			for (const t of list) {
				const prev = this.snapshots.get(t.id);
				const stateLower = (t.state ?? '').toLowerCase();
				const currArticleCount = t.article_count ?? 0;

				if (!prev) {
					// New ticket arrived
					if (isStaff && t.created_by_id !== currentUserId) {
						this.pushToast({
							ticketId: t.id,
							ticketNumber: t.number,
							title: `Tiket Masuk #${t.number}`,
							message: t.title,
							variant: 'ticket'
						});
					}
				} else if (t.updated_at !== prev.updated_at) {
					const byOtherUser = t.updated_by_id !== currentUserId;

					if (isStaff) {
						// Agent/Admin: notify on customer/other reply
						const hasNewReply =
							currArticleCount > prev.article_count ||
							t.last_contact_customer_at !== prev.last_contact_customer_at;
						if (byOtherUser && hasNewReply) {
							this.pushToast({
								ticketId: t.id,
								ticketNumber: t.number,
								title: `Balasan Baru #${t.number}`,
								message: t.title,
								variant: 'reply'
							});
						}
					} else {
						// Customer: notify ONLY when ticket is closed OR there is a reply from agent
						if (prev.state !== 'closed' && stateLower === 'closed') {
							this.pushToast({
								ticketId: t.id,
								ticketNumber: t.number,
								title: `Tiket #${t.number} Ditutup`,
								message: `${t.title} — Tiket Anda telah selesai ditangani.`,
								variant: 'closed'
							});
						} else {
							const hasAgentReply =
								byOtherUser &&
								(currArticleCount > prev.article_count ||
									t.last_contact_agent_at !== prev.last_contact_agent_at);
							if (hasAgentReply) {
								this.pushToast({
									ticketId: t.id,
									ticketNumber: t.number,
									title: `Balasan Petugas #${t.number}`,
									message: t.title,
									variant: 'reply'
								});
							}
						}
					}
				}

				this.snapshots.set(t.id, {
					state: stateLower,
					updated_at: t.updated_at,
					article_count: currArticleCount,
					last_contact_agent_at: t.last_contact_agent_at ?? null,
					last_contact_customer_at: t.last_contact_customer_at ?? null
				});
			}
		} catch {
			// Silent fail on transient poll errors
		}
	}

	private handleVisibilitySync = () => {
		if (typeof document !== 'undefined' && document.visibilityState === 'visible') {
			void this.pollTickets();
		}
	};

	private handleFocusSync = () => {
		void this.pollTickets();
	};

	startPolling() {
		if (typeof window === 'undefined') return;
		window.addEventListener('pointerdown', this.unlockAudio, { once: true });
		window.addEventListener('keydown', this.unlockAudio, { once: true });
		document.addEventListener('visibilitychange', this.handleVisibilitySync);
		window.addEventListener('focus', this.handleFocusSync);

		if (this.pollTimer) return;
		void this.pollTickets();
		this.pollTimer = setInterval(() => {
			void this.pollTickets();
		}, 10000);
	}

	stopPolling() {
		if (typeof window !== 'undefined') {
			document.removeEventListener('visibilitychange', this.handleVisibilitySync);
			window.removeEventListener('focus', this.handleFocusSync);
		}
		if (this.pollTimer) {
			clearInterval(this.pollTimer);
			this.pollTimer = null;
		}
		this.snapshots.clear();
		this.initialized = false;
	}
}

export const notifications = new NotificationState();
