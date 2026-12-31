<script module lang="ts">
	interface HoverTicketSummary {
		id: number;
		number: string;
		title: string;
		state?: string | null;
		created_at?: string;
	}

	interface HoverCardData {
		id: number;
		fullname: string;
		email?: string | null;
		role_name: string;
		is_staff: boolean;
		department?: string | null;
		phone?: string | null;
		mobile?: string | null;
		image?: string | null;
		banner?: Partial<ProfileBanner> | null;
		average_rating?: number;
		total_ratings?: number;
		can_view_reviews?: boolean;
		can_view_tickets?: boolean;
		ticket_count?: number;
		recent_tickets?: HoverTicketSummary[];
	}

	// Short-TTL module-level cache so hovering stays fast while syncing profile edits
	const hoverCache = new Map<number, { data: HoverCardData; fetchedAt: number }>();
	const HOVER_CACHE_TTL_MS = 10_000;

	export function clearHoverCardCache(userId?: number) {
		if (typeof userId === 'number') {
			hoverCache.delete(userId);
		} else {
			hoverCache.clear();
		}
	}
</script>

<script lang="ts">
	import { fly } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { goto } from '$app/navigation';
	import { api } from '#lib/api/client.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import {
		getBannerBackgroundStyle,
		isBannerDark,
		type ProfileBanner
	} from '#lib/utils/profile-banner.js';
	import { Mail, Phone, Building2, Star, Ticket, Loader2 } from '@lucide/svelte';

	let {
		userId,
		name,
		avatarHash = null,
		side = 'left',
		disablePopover = false
	}: {
		userId?: number;
		name: string;
		avatarHash?: string | null;
		side?: 'left' | 'right';
		disablePopover?: boolean;
	} = $props();

	let open = $state(false);
	let loading = $state(false);
	let data = $state<HoverCardData | null>(null);
	let closeTimer: ReturnType<typeof setTimeout> | null = null;

	function initials(value: string): string {
		const parts = value.trim().split(/\s+/);
		if (parts.length >= 2) return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
		return value.slice(0, 2).toUpperCase() || 'U';
	}

	async function ensureLoaded() {
		if (!userId) return;
		const cached = hoverCache.get(userId);
		const isFresh =
			cached &&
			Date.now() - cached.fetchedAt < HOVER_CACHE_TTL_MS &&
			(cached.data.image ?? null) === (avatarHash ?? null);
		if (isFresh) {
			data = cached.data;
			return;
		}
		if (loading) return;
		loading = true;
		try {
			const res = await api.get<HoverCardData>(`/api/v1/user_hover_card/${userId}`);
			hoverCache.set(userId, { data: res, fetchedAt: Date.now() });
			data = res;
		} catch {
			// Fallback to basic name if lookup fails
		} finally {
			loading = false;
		}
	}

	function handleEnter() {
		if (disablePopover) return;
		if (closeTimer) {
			clearTimeout(closeTimer);
			closeTimer = null;
		}
		open = true;
		void ensureLoaded();
	}

	function handleLeave() {
		closeTimer = setTimeout(() => {
			open = false;
		}, 160);
	}
</script>

<div
	class="relative inline-flex shrink-0"
	role="presentation"
	onmouseenter={handleEnter}
	onmouseleave={handleLeave}
	onfocusin={handleEnter}
	onfocusout={handleLeave}
>
	{#if userId && !disablePopover}
		<button
			type="button"
			onclick={() => goto(`/users/${userId}`)}
			aria-label="Lihat profil {name}"
			class="flex size-8 shrink-0 cursor-pointer items-center justify-center overflow-hidden rounded-full border bg-card text-[11px] font-bold text-primary focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary"
		>
			{#if avatarHash}
				<img src="/api/v1/users/image/{avatarHash}" alt={name} class="size-full object-cover" />
			{:else}
				{initials(name)}
			{/if}
		</button>
	{:else}
		<div
			aria-label="Profil {name}"
			class="flex size-8 shrink-0 items-center justify-center overflow-hidden rounded-full border bg-card text-[11px] font-bold text-primary"
		>
			{#if avatarHash}
				<img src="/api/v1/users/image/{avatarHash}" alt={name} class="size-full object-cover" />
			{:else}
				{initials(name)}
			{/if}
		</div>
	{/if}

	{#if open && userId && !disablePopover}
		<div
			transition:fly={{ y: 6, duration: 160, easing: cubicOut }}
			class="absolute top-10 z-50 w-72 max-w-[calc(100vw-2rem)] overflow-hidden rounded-xl border bg-popover text-left text-popover-foreground shadow-lg {side ===
			'right'
				? 'right-0'
				: 'left-0'}"
		>
			{#if loading && !data}
				<div class="flex items-center gap-2 p-3.5 text-xs text-muted-foreground">
					<Loader2 class="size-3.5 animate-spin text-primary" />
					<span>Memuat biodata...</span>
				</div>
			{:else}
				{@const display = data ?? {
					id: userId,
					fullname: name,
					role_name: 'Pengguna',
					is_staff: false
				}}
				{@const darkBanner = isBannerDark(display.banner)}
				<!-- Full-Header Banner Strip -->
				<div class="relative overflow-hidden px-3.5 py-3.5" style={getBannerBackgroundStyle(display.banner)}>
					{#if darkBanner}
						<div
							class="pointer-events-none absolute inset-0 bg-gradient-to-r from-black/75 via-black/50 to-black/35"
							aria-hidden="true"
						></div>
					{/if}
					<button
						type="button"
						onclick={() => goto(`/users/${userId}`)}
						class="relative z-10 flex w-full cursor-pointer items-center gap-3 rounded-lg text-left transition-opacity hover:opacity-90"
					>
						<div
							class="flex size-12 shrink-0 items-center justify-center overflow-hidden rounded-full border-2 {darkBanner
								? 'border-white/80'
								: 'border-border'} bg-muted text-xs font-bold text-primary shadow-sm"
						>
							{#if display.image || avatarHash}
								<img
									src="/api/v1/users/image/{display.image || avatarHash}"
									alt={display.fullname}
									class="size-full object-cover"
								/>
							{:else}
								{initials(display.fullname)}
							{/if}
						</div>
						<div class="min-w-0 flex-1">
							<p
								class="truncate text-sm font-semibold {darkBanner
									? 'text-white drop-shadow-xs'
									: 'text-foreground'}"
							>
								{display.fullname}
							</p>
							<Badge
								variant={display.is_staff ? 'default' : 'secondary'}
								class="mt-0.5 h-4 px-1.5 text-[10px] {darkBanner
									? 'border border-white/25 bg-black/40 text-white backdrop-blur-xs hover:bg-black/40'
									: display.is_staff
										? 'bg-primary text-primary-foreground hover:bg-primary'
										: ''}"
							>
								{display.role_name}
							</Badge>
						</div>
					</button>
				</div>

				<div class="px-3.5 pb-3.5">
					{#if display.email || display.department || display.mobile || display.phone}
						<div class="space-y-1.5 pt-2.5 text-xs text-muted-foreground">
							{#if display.email}
								<div class="flex items-center gap-2">
									<Mail class="size-3.5 shrink-0 text-muted-foreground/80" />
									<span class="truncate">{display.email}</span>
								</div>
							{/if}
							{#if display.department}
								<div class="flex items-center gap-2">
									<Building2 class="size-3.5 shrink-0 text-muted-foreground/80" />
									<span class="truncate">{display.department}</span>
								</div>
							{/if}
							{#if display.mobile || display.phone}
								<div class="flex items-center gap-2">
									<Phone class="size-3.5 shrink-0 text-muted-foreground/80" />
									<span class="truncate">{display.mobile || display.phone}</span>
								</div>
							{/if}
						</div>
					{/if}

					{#if display.is_staff && display.can_view_reviews !== false && display.average_rating !== undefined}
						<div class="mt-2.5 flex items-center justify-between rounded-lg border border-amber-500/25 bg-amber-500/10 px-2.5 py-2 text-xs">
							<div class="flex items-center gap-1.5 font-medium text-amber-700 dark:text-amber-300">
								<Star class="size-3.5 fill-amber-400 text-amber-500" />
								<span>Rating Layanan</span>
							</div>
							<div class="font-semibold text-amber-950 dark:text-amber-100">
								{#if (display.total_ratings ?? 0) > 0}
									{(display.average_rating ?? 0).toFixed(1)} / 5.0
									<span class="font-normal text-amber-700 dark:text-amber-300">({display.total_ratings})</span>
								{:else}
									<span class="font-normal text-amber-700 dark:text-amber-300">Belum ada ulasan</span>
								{/if}
							</div>
						</div>
					{:else if display.can_view_tickets}
						<div class="mt-2.5 border-t pt-2.5">
							<div class="mb-1.5 flex items-center justify-between text-xs font-semibold text-foreground">
								<span class="flex items-center gap-1.5">
									<Ticket class="size-3.5 text-primary" />
									Tiket Diajukan
								</span>
								<Badge variant="outline" class="h-4 px-1.5 text-[10px]">
									{display.ticket_count ?? 0} tiket
								</Badge>
							</div>
							{#if display.recent_tickets && display.recent_tickets.length > 0}
								<div class="max-h-32 space-y-1 overflow-y-auto pr-0.5">
									{#each display.recent_tickets as t (t.id)}
										<a
											href="/tickets/{t.id}"
											class="block rounded-md border bg-muted/40 px-2 py-1 text-[11px] transition-colors hover:border-primary/40 hover:bg-accent/60"
										>
											<div class="flex items-center justify-between gap-1.5">
												<span class="font-semibold text-accent-foreground">#{t.number}</span>
												{#if t.state}
													<span class="truncate text-[10px] text-muted-foreground">{t.state}</span>
												{/if}
											</div>
											<p class="truncate text-foreground">{t.title}</p>
										</a>
									{/each}
								</div>
							{:else}
								<p class="text-[11px] text-muted-foreground">Belum ada tiket.</p>
							{/if}
						</div>
					{/if}

					<div class="mt-2.5 border-t pt-2">
						<button
							type="button"
							onclick={() => goto(`/users/${userId}`)}
							class="flex w-full cursor-pointer items-center justify-center rounded-lg border bg-muted/40 px-2.5 py-1.5 text-[11px] font-semibold text-foreground transition-colors hover:border-primary/40 hover:bg-accent"
						>
							Lihat Profil Lengkap
						</button>
					</div>
				</div>
			{/if}
		</div>
	{/if}
</div>
