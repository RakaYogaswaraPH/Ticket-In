<script lang="ts">
	import { page } from '$app/state';
	import { api, ApiError } from '#lib/api/client.js';
	import {
		getBannerBackgroundStyle,
		isBannerDark,
		type ProfileBanner
	} from '#lib/utils/profile-banner.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import {
		ArrowLeft,
		AlertCircle,
		Building2,
		Calendar,
		CheckCircle2,
		Clock,
		KeyRound,
		Loader2,
		Mail,
		MapPin,
		MessageSquare,
		Phone,
		Shield,
		Star,
		StickyNote,
		Ticket,
		User,
		Users
	} from '@lucide/svelte';

	interface ProfileReview {
		id: number;
		rating: number;
		comment?: string | null;
		created_at?: string | null;
		ticket_id?: number;
		ticket_number?: string | null;
		ticket_title?: string | null;
		customer_id?: number;
		customer_name?: string | null;
	}

	interface ProfileTicket {
		id: number;
		number: string;
		title: string;
		state?: string | null;
		priority?: string | null;
		group?: string | null;
		created_at?: string | null;
		updated_at?: string | null;
	}

	interface UserProfileDetail {
		id: number;
		fullname: string;
		firstname?: string | null;
		lastname?: string | null;
		role_name: string;
		is_staff: boolean;
		is_self: boolean;
		viewer_is_admin: boolean;
		viewer_is_agent: boolean;
		email?: string | null;
		department?: string | null;
		organization?: string | null;
		image?: string | null;
		banner?: Partial<ProfileBanner> | null;
		phone?: string | null;
		mobile?: string | null;
		created_at?: string | null;
		login?: string | null;
		active?: boolean;
		address?: string | null;
		note?: string | null;
		last_login?: string | null;
		roles?: string[];
		groups?: string[];
		ratings?: {
			average: number;
			total: number;
			can_see_ticket_details: boolean;
			reviews: ProfileReview[];
		};
		staff_stats?: {
			handled_tickets_count: number;
			closed_tickets_count: number;
		};
		can_view_tickets?: boolean;
		ticket_count?: number;
		tickets?: ProfileTicket[];
	}

	let profile = $state<UserProfileDetail | null>(null);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);
	let lastLoadedId = $state<string | null>(null);

	const userId = $derived(page.params.id ?? '');

	function initials(value: string): string {
		const parts = value.trim().split(/\s+/);
		if (parts.length >= 2) return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
		return value.slice(0, 2).toUpperCase() || 'U';
	}

	function formatDate(iso?: string | null, withTime = false): string {
		if (!iso) return '—';
		const d = new Date(iso);
		if (Number.isNaN(d.getTime())) return '—';
		return d.toLocaleDateString('id-ID', {
			day: 'numeric',
			month: 'short',
			year: 'numeric',
			...(withTime ? { hour: '2-digit', minute: '2-digit' } : {})
		});
	}

	function stateBadgeClass(state?: string | null): string {
		const s = (state ?? '').toLowerCase();
		if (s === 'closed' || s === 'selesai') {
			return 'border-emerald-500/30 bg-emerald-500/10 text-emerald-700 dark:text-emerald-300';
		}
		if (s === 'open' || s === 'new' || s === 'baru') {
			return 'border-amber-500/30 bg-amber-500/10 text-amber-700 dark:text-amber-300';
		}
		if (s.includes('pending')) {
			return 'border-blue-500/30 bg-blue-500/10 text-blue-700 dark:text-blue-300';
		}
		return 'border-border bg-muted text-muted-foreground';
	}

	async function loadProfile(id: string) {
		if (!id) return;
		loading = true;
		errorMessage = null;
		try {
			profile = await api.get<UserProfileDetail>(`/api/v1/user_profile/${id}`);
			lastLoadedId = id;
		} catch (err) {
			profile = null;
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat profil pengguna.';
		} finally {
			loading = false;
		}
	}

	$effect(() => {
		const currentId = userId;
		if (currentId && currentId !== lastLoadedId) {
			void loadProfile(currentId);
		}
	});
</script>

<svelte:head>
	<title>{profile ? `${profile.fullname} — Profil` : 'Profil Pengguna'}</title>
</svelte:head>

<div class="@container mx-auto max-w-5xl space-y-5">
	<!-- Top Back Bar -->
	<div class="flex items-center justify-between gap-3">
		<Button
			variant="outline"
			size="sm"
			class="gap-1.5"
			onclick={() => {
				if (typeof window !== 'undefined' && window.history.length > 1) {
					window.history.back();
				} else {
					window.location.href = '/';
				}
			}}
		>
			<ArrowLeft class="size-3.5" />
			<span>Kembali</span>
		</Button>
	</div>

	{#if loading}
		<Card.Root>
			<Card.Content class="flex items-center justify-center gap-2.5 py-16 text-sm text-muted-foreground">
				<Loader2 class="size-4 animate-spin text-primary" />
				<span>Memuat biodata pengguna...</span>
			</Card.Content>
		</Card.Root>
	{:else if errorMessage}
		<Card.Root class="border-destructive/30">
			<Card.Content class="flex items-center gap-2.5 py-10 text-sm text-destructive">
				<AlertCircle class="size-4 shrink-0" />
				<span>{errorMessage}</span>
			</Card.Content>
		</Card.Root>
	{:else if profile}
		<!-- Profile Header Card (Full-Card Banner) -->
		{@const darkBanner = isBannerDark(profile.banner)}
		<Card.Root class="relative overflow-hidden" style={getBannerBackgroundStyle(profile.banner)}>
			{#if darkBanner}
				<div
					class="pointer-events-none absolute inset-0 bg-gradient-to-r from-black/75 via-black/45 to-black/35"
					aria-hidden="true"
				></div>
			{/if}
			<Card.Content class="relative z-10 p-6">
				<div class="flex flex-col gap-4 @md:flex-row @md:items-center @md:justify-between">
					<div class="flex items-center gap-4">
						<div
							class="flex size-20 shrink-0 items-center justify-center overflow-hidden rounded-2xl border-3 {darkBanner
								? 'border-white/80'
								: 'border-border'} bg-muted text-xl font-bold text-primary shadow-md"
						>
							{#if profile.image}
								<img
									src="/api/v1/users/image/{profile.image}"
									alt={profile.fullname}
									class="size-full object-cover"
								/>
							{:else}
								{initials(profile.fullname)}
							{/if}
						</div>
						<div class="min-w-0">
							<div class="flex flex-wrap items-center gap-2">
								<h1
									class="truncate text-xl font-bold tracking-tight {darkBanner
										? 'text-white drop-shadow-xs'
										: 'text-foreground'}"
								>
									{profile.fullname}
								</h1>
								<Badge
									variant={profile.is_staff ? 'default' : 'secondary'}
									class={darkBanner
										? 'border border-white/25 bg-black/35 text-white backdrop-blur-md'
										: profile.is_staff
											? 'bg-primary text-primary-foreground'
											: ''}
								>
									{profile.role_name}
								</Badge>
								{#if profile.viewer_is_admin && typeof profile.active === 'boolean'}
									<Badge
										variant="outline"
										class={profile.active
											? darkBanner
												? 'border-emerald-300/40 bg-emerald-500/25 text-emerald-100 backdrop-blur-xs'
												: 'border-emerald-500/30 bg-emerald-500/10 text-emerald-700 dark:text-emerald-300'
											: 'border-destructive/40 bg-destructive/20 text-red-100'}
									>
										{profile.active ? 'Aktif' : 'Nonaktif'}
									</Badge>
								{/if}
							</div>
							{#if profile.viewer_is_admin}
								<p
									class="mt-0.5 truncate text-sm {darkBanner
										? 'text-white/85'
										: 'text-muted-foreground'}"
								>
									{[profile.department, profile.organization].filter(Boolean).join(' • ') ||
										profile.email ||
										'—'}
								</p>
							{/if}
						</div>
					</div>

					<!-- Right summary pill -->
					{#if profile.is_staff && profile.ratings}
						<div
							class="flex items-center gap-3 rounded-xl border px-4 py-2.5 {darkBanner
								? 'border-white/25 bg-black/35 text-white backdrop-blur-md'
								: 'border-amber-500/25 bg-amber-500/10'}"
						>
							<Star class="size-5 fill-amber-400 text-amber-500" />
							<div>
								<p
									class="text-xs font-medium {darkBanner
										? 'text-amber-200'
										: 'text-amber-700 dark:text-amber-300'}"
								>
									Rating Layanan
								</p>
								<p
									class="text-base font-bold {darkBanner
										? 'text-white'
										: 'text-amber-950 dark:text-amber-100'}"
								>
									{#if profile.ratings.total > 0}
										{profile.ratings.average.toFixed(1)}
										<span
											class="text-xs font-normal {darkBanner
												? 'text-white/80'
												: 'text-amber-700 dark:text-amber-300'}"
										>
											/ 5.0 ({profile.ratings.total} ulasan)
										</span>
									{:else}
										<span
											class="text-sm font-medium {darkBanner
												? 'text-amber-200'
												: 'text-amber-700 dark:text-amber-300'}"
										>
											Belum ada ulasan
										</span>
									{/if}
								</p>
							</div>
						</div>
					{:else if !profile.is_staff && profile.can_view_tickets}
						<div
							class="flex items-center gap-3 rounded-xl border px-4 py-2.5 {darkBanner
								? 'border-white/25 bg-black/35 text-white backdrop-blur-md'
								: 'bg-muted/40'}"
						>
							<Ticket class="size-5 {darkBanner ? 'text-amber-300' : 'text-primary'}" />
							<div>
								<p class="text-xs font-medium {darkBanner ? 'text-white/80' : 'text-muted-foreground'}">
									Total Tiket Diajukan
								</p>
								<p class="text-base font-bold {darkBanner ? 'text-white' : 'text-foreground'}">
									{profile.ticket_count ?? 0} tiket
								</p>
							</div>
						</div>
					{/if}
				</div>
			</Card.Content>
		</Card.Root>

		<div class="grid gap-5 {profile.viewer_is_admin ? '@3xl:grid-cols-12' : ''}">
			{#if profile.viewer_is_admin}
				<!-- Left Column: Biodata (Admin Only) -->
				<div class="space-y-5 @3xl:col-span-5">
				<Card.Root>
					<Card.Header class="pb-3">
						<Card.Title class="flex items-center gap-2 text-sm font-semibold">
							<User class="size-4 text-primary" />
							Biodata Pengguna
						</Card.Title>
					</Card.Header>
					<Card.Content class="space-y-3 text-sm">
						{#if profile.email}
							<div class="flex items-start gap-2.5">
								<Mail class="mt-0.5 size-4 shrink-0 text-muted-foreground" />
								<div class="min-w-0">
									<p class="text-[11px] font-medium text-muted-foreground">Email</p>
									<p class="break-all font-medium text-foreground">{profile.email}</p>
								</div>
							</div>
						{/if}

						{#if profile.viewer_is_admin && profile.login}
							<div class="flex items-start gap-2.5">
								<KeyRound class="mt-0.5 size-4 shrink-0 text-muted-foreground" />
								<div class="min-w-0">
									<p class="text-[11px] font-medium text-muted-foreground">Username / Login</p>
									<p class="break-all font-mono text-xs font-medium text-foreground">{profile.login}</p>
								</div>
							</div>
						{/if}

						{#if profile.phone || profile.mobile}
							<div class="flex items-start gap-2.5">
								<Phone class="mt-0.5 size-4 shrink-0 text-muted-foreground" />
								<div class="min-w-0">
									<p class="text-[11px] font-medium text-muted-foreground">Telepon / HP</p>
									<p class="font-medium text-foreground">{profile.mobile || profile.phone}</p>
									{#if profile.mobile && profile.phone && profile.mobile !== profile.phone}
										<p class="text-xs text-muted-foreground">{profile.phone}</p>
									{/if}
								</div>
							</div>
						{/if}

						{#if profile.department}
							<div class="flex items-start gap-2.5">
								<Building2 class="mt-0.5 size-4 shrink-0 text-muted-foreground" />
								<div class="min-w-0">
									<p class="text-[11px] font-medium text-muted-foreground">Departemen</p>
									<p class="font-medium text-foreground">{profile.department}</p>
								</div>
							</div>
						{/if}

						{#if profile.organization}
							<div class="flex items-start gap-2.5">
								<Users class="mt-0.5 size-4 shrink-0 text-muted-foreground" />
								<div class="min-w-0">
									<p class="text-[11px] font-medium text-muted-foreground">Organisasi</p>
									<p class="font-medium text-foreground">{profile.organization}</p>
								</div>
							</div>
						{/if}

						{#if profile.viewer_is_admin && profile.address}
							<div class="flex items-start gap-2.5">
								<MapPin class="mt-0.5 size-4 shrink-0 text-muted-foreground" />
								<div class="min-w-0">
									<p class="text-[11px] font-medium text-muted-foreground">Alamat</p>
									<p class="whitespace-pre-line font-medium text-foreground">{profile.address}</p>
								</div>
							</div>
						{/if}

						{#if profile.created_at}
							<div class="flex items-start gap-2.5">
								<Calendar class="mt-0.5 size-4 shrink-0 text-muted-foreground" />
								<div class="min-w-0">
									<p class="text-[11px] font-medium text-muted-foreground">Bergabung Sejak</p>
									<p class="font-medium text-foreground">{formatDate(profile.created_at)}</p>
								</div>
							</div>
						{/if}

						{#if profile.viewer_is_admin && profile.last_login}
							<div class="flex items-start gap-2.5">
								<Clock class="mt-0.5 size-4 shrink-0 text-muted-foreground" />
								<div class="min-w-0">
									<p class="text-[11px] font-medium text-muted-foreground">Login Terakhir</p>
									<p class="font-medium text-foreground">{formatDate(profile.last_login, true)}</p>
								</div>
							</div>
						{/if}
					</Card.Content>
				</Card.Root>

				<!-- Admin-only Extended Info -->
				<Card.Root>
					<Card.Header class="pb-3">
						<Card.Title class="flex items-center gap-2 text-sm font-semibold">
							<Shield class="size-4 text-primary" />
							Informasi Lengkap (Admin)
						</Card.Title>
					</Card.Header>
					<Card.Content class="space-y-4 text-xs">
						{#if profile.staff_stats}
							<div class="grid grid-cols-2 gap-2.5">
								<div class="rounded-lg border bg-muted/30 p-3">
									<p class="text-[11px] text-muted-foreground">Tiket Ditangani</p>
									<p class="mt-1 text-lg font-bold text-foreground">
										{profile.staff_stats.handled_tickets_count}
									</p>
								</div>
								<div class="rounded-lg border bg-muted/30 p-3">
									<p class="flex items-center gap-1 text-[11px] text-muted-foreground">
										<CheckCircle2 class="size-3 text-emerald-500" />
										Ditutup
									</p>
									<p class="mt-1 text-lg font-bold text-foreground">
										{profile.staff_stats.closed_tickets_count}
									</p>
								</div>
							</div>
						{/if}

						{#if profile.roles && profile.roles.length > 0}
							<div>
								<p class="mb-1.5 text-[11px] font-medium text-muted-foreground">Role Akses</p>
								<div class="flex flex-wrap gap-1.5">
									{#each profile.roles as r (r)}
										<Badge variant="outline" class="text-[11px]">{r}</Badge>
									{/each}
								</div>
							</div>
						{/if}

						{#if profile.groups && profile.groups.length > 0}
							<div>
								<p class="mb-1.5 text-[11px] font-medium text-muted-foreground">Group</p>
								<div class="flex flex-wrap gap-1.5">
									{#each profile.groups as g (g)}
										<Badge variant="secondary" class="text-[11px]">{g}</Badge>
									{/each}
								</div>
							</div>
						{/if}

						{#if profile.note}
							<div>
								<p class="mb-1 flex items-center gap-1 text-[11px] font-medium text-muted-foreground">
									<StickyNote class="size-3" />
									Catatan Admin
								</p>
								<p class="whitespace-pre-line rounded-lg border bg-muted/30 p-2.5 text-foreground">
									{profile.note}
								</p>
							</div>
						{/if}
					</Card.Content>
				</Card.Root>
				</div>
			{/if}

			<!-- Right Column: Ratings (for Admin/Agent) OR Tickets (for Customer) -->
			<div class="space-y-5 {profile.viewer_is_admin ? '@3xl:col-span-7' : ''}">
				{#if profile.is_staff && profile.ratings}
					<Card.Root>
						<Card.Header class="pb-3">
							<div class="flex items-center justify-between gap-2">
								<Card.Title class="flex items-center gap-2 text-sm font-semibold">
									<Star class="size-4 fill-amber-400 text-amber-500" />
									Ulasan & Rating Layanan
								</Card.Title>
								<Badge variant="outline" class="text-[11px]">
									{profile.ratings.total} ulasan
								</Badge>
							</div>
							{#if !profile.ratings.can_see_ticket_details}
								<Card.Description class="text-xs">
									Menampilkan penilaian bintang dan komentar pelanggan untuk menjaga privasi tiket.
								</Card.Description>
							{/if}
						</Card.Header>
						<Card.Content>
							{#if profile.ratings.reviews.length === 0}
								<div class="flex flex-col items-center justify-center rounded-xl border border-dashed py-12 text-center">
									<MessageSquare class="mb-2 size-7 text-muted-foreground/40" />
									<p class="text-sm font-medium text-muted-foreground">Belum ada ulasan layanan</p>
								</div>
							{:else}
								<div class="space-y-3">
									{#each profile.ratings.reviews as rev (rev.id)}
										<div class="rounded-xl border bg-muted/20 p-3.5">
											<div class="flex flex-wrap items-center justify-between gap-2">
												<div class="flex items-center gap-1">
													{#each [1, 2, 3, 4, 5] as star (star)}
														<Star
															class="size-3.5 {star <= rev.rating
																? 'fill-amber-400 text-amber-500'
																: 'text-muted-foreground/30'}"
														/>
													{/each}
													<span class="ml-1.5 text-xs font-semibold text-foreground">
														{rev.rating}.0 / 5.0
													</span>
												</div>
												{#if rev.created_at}
													<span class="text-[11px] text-muted-foreground">
														{formatDate(rev.created_at, true)}
													</span>
												{/if}
											</div>

											{#if rev.comment}
												<p class="mt-2 whitespace-pre-line text-sm leading-relaxed text-foreground">
													{rev.comment}
												</p>
											{:else}
												<p class="mt-2 text-xs italic text-muted-foreground">
													Tidak ada komentar tambahan.
												</p>
											{/if}

											{#if profile.ratings.can_see_ticket_details && rev.ticket_number}
												<div class="mt-2.5 flex flex-wrap items-center justify-between gap-2 border-t pt-2 text-[11px] text-muted-foreground">
													<a
														href="/tickets/{rev.ticket_id}"
														class="inline-flex items-center gap-1.5 font-semibold text-primary hover:underline"
													>
														<Ticket class="size-3" />
														<span>#{rev.ticket_number}</span>
														{#if rev.ticket_title}
															<span class="max-w-[240px] truncate font-normal text-foreground">
																{rev.ticket_title}
															</span>
														{/if}
													</a>
													{#if rev.customer_name}
														<span>oleh {rev.customer_name}</span>
													{/if}
												</div>
											{/if}
										</div>
									{/each}
								</div>
							{/if}
						</Card.Content>
					</Card.Root>
				{:else if !profile.is_staff && profile.can_view_tickets}
					<Card.Root>
						<Card.Header class="pb-3">
							<div class="flex items-center justify-between gap-2">
								<Card.Title class="flex items-center gap-2 text-sm font-semibold">
									<Ticket class="size-4 text-primary" />
									Tiket yang Diajukan
								</Card.Title>
								<Badge variant="outline" class="text-[11px]">
									{profile.ticket_count ?? 0} tiket
								</Badge>
							</div>
						</Card.Header>
						<Card.Content>
							{#if !profile.tickets || profile.tickets.length === 0}
								<div class="flex flex-col items-center justify-center rounded-xl border border-dashed py-12 text-center">
									<Ticket class="mb-2 size-7 text-muted-foreground/40" />
									<p class="text-sm font-medium text-muted-foreground">
										Customer ini belum pernah mengajukan tiket.
									</p>
								</div>
							{:else}
								<div class="divide-y rounded-xl border">
									{#each profile.tickets as t (t.id)}
										<a
											href="/tickets/{t.id}"
											class="flex flex-col gap-1.5 p-3.5 transition-colors hover:bg-muted/50 @md:flex-row @md:items-center @md:justify-between"
										>
											<div class="min-w-0 flex-1">
												<div class="flex items-center gap-2">
													<span class="font-mono text-xs font-semibold text-primary">
														#{t.number}
													</span>
													<span class="truncate text-sm font-medium text-foreground">
														{t.title}
													</span>
												</div>
												<p class="mt-0.5 text-[11px] text-muted-foreground">
													{[t.group, t.priority, formatDate(t.created_at, true)]
														.filter(Boolean)
														.join(' • ')}
												</p>
											</div>
											{#if t.state}
												<Badge variant="outline" class="w-fit shrink-0 text-[11px] {stateBadgeClass(t.state)}">
													{t.state}
												</Badge>
											{/if}
										</a>
									{/each}
								</div>
							{/if}
						</Card.Content>
					</Card.Root>
				{:else}
					<Card.Root>
						<Card.Content class="flex flex-col items-center justify-center py-12 text-center text-muted-foreground">
							<User class="mb-2 size-7 opacity-40" />
							<p class="text-sm font-medium">Profil dasar pengguna</p>
							<p class="mt-0.5 text-xs">Riwayat tiket hanya dapat dilihat oleh pemilik akun atau tim layanan.</p>
						</Card.Content>
					</Card.Root>
				{/if}
			</div>
		</div>
	{/if}
</div>
