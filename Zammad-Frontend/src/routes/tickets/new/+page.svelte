<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { goto } from '$app/navigation';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { formatPriorityLabel } from '#lib/utils.js';
	import type { ZammadLookupItem, ZammadTicket } from '#lib/types/zammad.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { ArrowLeft, AlertCircle, Send } from '@lucide/svelte';

	let title = $state('');
	let defaultGroupId = $state(1);
	let priorityId = $state('');
	let body = $state('');

	let priorities = $state<ZammadLookupItem[]>([]);
	let submitting = $state(false);
	let errorMessage = $state<string | null>(null);

	$effect(() => {
		if (auth.initialized && auth.isAgent) {
			void goto('/tickets', { replaceState: true });
		}
	});

	async function loadMeta() {
		if (auth.isAgent) return;
		try {
			const [gRes, pRes] = await Promise.all([
				api.get<ZammadLookupItem[]>('/api/v1/groups').catch(() => []),
				api.get<ZammadLookupItem[]>('/api/v1/ticket_priorities').catch(() => [])
			]);
			const activeGroups = (gRes ?? []).filter((g) => g.active !== false);
			if (activeGroups.length > 0) defaultGroupId = activeGroups[0].id;

			priorities = (pRes ?? []).filter((p) => p.active !== false);
			const normal = priorities.find((p) => p.name.toLowerCase().includes('normal'));
			if (normal) priorityId = String(normal.id);
			else if (priorities.length > 0) priorityId = String(priorities[0].id);
		} catch {
			// Fallback to defaultGroupId = 1
		}
	}

	async function handleSubmit(event: SubmitEvent) {
		event.preventDefault();
		if (auth.isAgent || !title.trim() || !body.trim()) return;

		submitting = true;
		errorMessage = null;
		try {
			const payload: Record<string, unknown> = {
				title: title.trim(),
				group_id: defaultGroupId,
				article: {
					subject: title.trim(),
					body: body.trim(),
					type: 'note',
					internal: false
				}
			};

			if (priorityId) payload.priority_id = Number(priorityId);
			if (auth.user?.id) {
				payload.customer_id = auth.user.id;
			}

			const created = await api.post<ZammadTicket>('/api/v1/tickets', payload);
			await goto(`/tickets/${created.id}`);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal membuat tiket baru.';
		} finally {
			submitting = false;
		}
	}

	onMount(() => {
		if (auth.isAgent) {
			void goto('/tickets', { replaceState: true });
			return;
		}
		void loadMeta();
	});
</script>

<svelte:head>
	<title>Buat Tiket Baru — {branding.config.app_name}</title>
</svelte:head>

{#if !auth.isAgent}
	<div class="mx-auto max-w-2xl space-y-6">
		<div class="flex items-center gap-3">
			<Button variant="outline" size="icon" href="/tickets" aria-label="Kembali">
				<ArrowLeft class="size-4" />
			</Button>
			<div>
				<h2 class="text-2xl font-bold tracking-tight">Buat Tiket Baru</h2>
				<p class="text-sm text-muted-foreground">
					Sampaikan kendala atau permintaan layanan IT Anda.
				</p>
			</div>
		</div>

		<Card.Root>
			<Card.Content class="pt-6">
				<form onsubmit={handleSubmit} class="space-y-4">
					{#if errorMessage}
						<div
							role="alert"
							class="flex items-center gap-2 rounded-md border border-destructive/30 bg-destructive/10 p-3 text-sm text-destructive"
						>
							<AlertCircle class="size-4 shrink-0" />
							<span>{errorMessage}</span>
						</div>
					{/if}

					<div class="space-y-2">
						<Label for="title">Judul / Subjek Tiket</Label>
						<Input
							id="title"
							type="text"
							bind:value={title}
							placeholder="Contoh: Gangguan koneksi VPN kantor"
							required
							disabled={submitting}
						/>
					</div>

					<div class="space-y-2">
						<Label for="priority">Tingkat Prioritas</Label>
						<select
							id="priority"
							bind:value={priorityId}
							disabled={submitting}
							class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm shadow-xs"
						>
							{#if priorities.length === 0}
								<option value="1">Rendah</option>
								<option value="2">Normal</option>
								<option value="3">Mendesak</option>
							{:else}
								{#each priorities as p (p.id)}
									<option value={String(p.id)}>{formatPriorityLabel(p.name)}</option>
								{/each}
							{/if}
						</select>
					</div>

					<div class="space-y-2">
						<Label for="body">Deskripsi Kendala</Label>
						<textarea
							id="body"
							bind:value={body}
							rows="6"
							required
							disabled={submitting}
							placeholder="Jelaskan detail kendala yang dialami..."
							class="flex w-full rounded-md border border-input bg-background px-3 py-2 text-sm shadow-xs focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-ring"
						></textarea>
					</div>

					<div class="flex justify-end gap-2 pt-2">
						<Button variant="outline" href="/tickets" disabled={submitting}>Batal</Button>
						<Button type="submit" disabled={submitting}>
							<Send class="mr-2 size-4" />
							{submitting ? 'Mengirim...' : 'Kirim Tiket'}
						</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>
	</div>
{/if}
