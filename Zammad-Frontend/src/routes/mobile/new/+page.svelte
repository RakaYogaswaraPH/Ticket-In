<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { goto } from '$app/navigation';
	import { api, ApiError } from '#lib/api/client.js';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { formatPriorityLabel } from '#lib/utils.js';
	import { ticketCreateSchema } from '#lib/schemas/security.js';
	import type { ZammadLookupItem, ZammadTicket } from '#lib/types/zammad.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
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
<div class="space-y-4">
	<h1 class="text-lg font-bold tracking-tight">Buat Tiket Baru</h1>

	{#if errorMessage}
		<div class="flex items-center gap-2 rounded-lg border border-destructive/30 bg-destructive/10 p-3 text-xs text-destructive">
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	<form onsubmit={handleSubmit} class="space-y-3.5 rounded-xl border bg-white p-4 shadow-2xs">
		<div class="space-y-1.5">
			<Label for="m-title">Judul Keluhan</Label>
			<Input
				id="m-title"
				bind:value={title}
				placeholder="Contoh: WiFi kantor tidak terhubung"
				disabled={submitting}
				required
			/>
		</div>

		<div class="space-y-1.5">
			<Label for="m-prio">Tingkat Prioritas</Label>
			<select
				id="m-prio"
				bind:value={priorityId}
				disabled={submitting}
				class="flex h-10 w-full rounded-md border border-input bg-background px-3 text-sm"
			>
				{#each priorities as p (p.id)}
					<option value={String(p.id)}>{formatPriorityLabel(p.name)}</option>
				{/each}
			</select>
		</div>

		<div class="space-y-1.5">
			<Label for="m-body">Detail Masalah</Label>
			<textarea
				id="m-body"
				bind:value={body}
				rows="5"
				disabled={submitting}
				placeholder="Jelaskan kendala yang Anda alami..."
				class="flex w-full rounded-md border border-input bg-background px-3 py-2 text-sm"
				required
			></textarea>
		</div>

		<Button type="submit" disabled={submitting} class="w-full">
			<Send class="mr-2 size-4" />
			{submitting ? 'Mengirim...' : 'Kirim Tiket'}
		</Button>
	</form>
</div>
{/if}
