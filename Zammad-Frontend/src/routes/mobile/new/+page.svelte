<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { goto } from '$app/navigation';
	import { fade } from 'svelte/transition';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { formatPriorityLabel } from '#lib/utils.js';
	import { ticketCreateSchema } from '#lib/schemas/security.js';
	import type { ZammadLookupItem, ZammadTicket } from '#lib/types/zammad.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { AlertCircle, Send } from '@lucide/svelte';

	let title = $state('');
	let body = $state('');
	let priorityId = $state('');
	let defaultGroupId = $state<number>(1);
	let priorities = $state<ZammadLookupItem[]>([]);
	let submitting = $state(false);
	let errorMessage = $state<string | null>(null);

	$effect(() => {
		if (auth.initialized && auth.isAgent) {
			void goto('/mobile', { replaceState: true });
		}
	});

	onMount(async () => {
		if (auth.isAgent) {
			await goto('/mobile', { replaceState: true });
			return;
		}
		try {
			const [pRes, gRes] = await Promise.all([
				api.get<ZammadLookupItem[]>('/api/v1/ticket_priorities').catch(() => []),
				api.get<ZammadLookupItem[]>('/api/v1/groups').catch(() => [])
			]);
			priorities = (pRes ?? []).filter((p) => p.active !== false);
			const activeGroups = (gRes ?? []).filter((g) => g.active !== false);
			if (activeGroups.length > 0) defaultGroupId = activeGroups[0].id;
			const normal = priorities.find((p) => p.name.toLowerCase().includes('normal'));
			if (normal) priorityId = String(normal.id);
			else if (priorities[0]) priorityId = String(priorities[0].id);
		} catch {
			// defaults
		}
	});

	async function handleSubmit(event: SubmitEvent) {
		event.preventDefault();
		if (auth.isAgent) return;
		errorMessage = null;

		const parsed = ticketCreateSchema.safeParse({ title, body, priorityId });
		if (!parsed.success) {
			errorMessage = parsed.error.issues[0]?.message ?? 'Data tiket tidak valid.';
			return;
		}

		submitting = true;
		try {
			const created = await api.post<ZammadTicket>('/api/v1/tickets', {
				title: parsed.data.title,
				group_id: defaultGroupId,
				priority_id: Number(parsed.data.priorityId),
				customer_id: auth.user?.id,
				article: {
					subject: parsed.data.title,
					body: parsed.data.body,
					type: 'web',
					internal: false
				}
			});
			await goto(`/mobile/tickets/${created.id}`);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal membuat tiket.';
		} finally {
			submitting = false;
		}
	}
</script>

<svelte:head>
	<title>Buat Tiket — {branding.config.app_name}</title>
</svelte:head>

{#if !auth.isAgent}
	<div class="mx-auto max-w-md space-y-4">
		<div class="pt-0.5">
			<h1 class="text-[26px] leading-tight font-bold tracking-tight text-foreground">
				Buat Tiket
			</h1>
			<p class="mt-0.5 text-xs font-medium text-muted-foreground">
				Sampaikan kendala IT Anda kepada tim dukungan.
			</p>
		</div>

		{#if errorMessage}
			<div
				transition:fade={{ duration: 150 }}
				role="alert"
				class="flex items-center gap-2 rounded-2xl border border-destructive/25 bg-destructive/10 px-3.5 py-3 text-xs font-medium text-destructive"
			>
				<AlertCircle class="size-4 shrink-0" />
				<span>{errorMessage}</span>
			</div>
		{/if}

		<form onsubmit={handleSubmit} class="space-y-4">
			<section class="divide-y divide-border/60 overflow-hidden rounded-2xl border border-border/70 bg-card shadow-[0_1px_2px_rgba(0,0,0,0.03)]">
				<label class="block px-4 py-3 transition-colors focus-within:bg-muted/30">
					<span class="block text-[10px] font-semibold tracking-wide text-muted-foreground uppercase">
						Judul Keluhan
					</span>
					<input
						id="m-title"
						type="text"
						bind:value={title}
						placeholder="Contoh: WiFi kantor tidak terhubung"
						disabled={submitting}
						required
						class="mt-1 h-9 w-full bg-transparent text-[14px] font-medium text-foreground placeholder:text-muted-foreground/60 focus:outline-none disabled:opacity-50"
					/>
				</label>

				<div class="px-4 py-3">
					<span class="block text-[10px] font-semibold tracking-wide text-muted-foreground uppercase">
						Prioritas
					</span>
					<div class="mt-2 grid grid-cols-3 gap-1.5">
						{#each priorities as p (p.id)}
							{@const selected = priorityId === String(p.id)}
							<button
								type="button"
								disabled={submitting}
								onclick={() => (priorityId = String(p.id))}
								class="min-h-11 rounded-xl border px-2 text-xs font-semibold transition-all active:scale-95 {selected
									? 'border-primary bg-primary text-primary-foreground shadow-xs'
									: 'border-border/70 bg-muted/40 text-foreground/80 hover:bg-muted'}"
							>
								{formatPriorityLabel(p.name)}
							</button>
						{/each}
					</div>
				</div>

				<label class="block px-4 py-3 transition-colors focus-within:bg-muted/30">
					<span class="block text-[10px] font-semibold tracking-wide text-muted-foreground uppercase">
						Detail Masalah
					</span>
					<textarea
						id="m-body"
						bind:value={body}
						rows="5"
						disabled={submitting}
						placeholder="Jelaskan kendala, lokasi, atau langkah yang sudah dicoba..."
						required
						class="mt-1 w-full resize-none bg-transparent text-[14px] leading-relaxed text-foreground placeholder:text-muted-foreground/60 focus:outline-none disabled:opacity-50"
					></textarea>
				</label>
			</section>

			<Button
				type="submit"
				disabled={submitting || !title.trim() || !body.trim()}
				class="h-12 w-full rounded-2xl text-sm font-semibold shadow-sm"
			>
				<Send class="mr-2 size-4" />
				{submitting ? 'Mengirim...' : 'Kirim Tiket'}
			</Button>
		</form>
	</div>
{/if}
