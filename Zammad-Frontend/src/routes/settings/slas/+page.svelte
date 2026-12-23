<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { api, ApiError } from '#lib/api/client.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import { Plus, RefreshCw, AlertCircle, Clock, Trash2, X, Pencil, CheckCircle2 } from '@lucide/svelte';

	interface SlaItem {
		id: number;
		name: string;
		first_response_time?: number | null;
		update_time?: number | null;
		solution_time?: number | null;
	}

	let slas = $state<SlaItem[]>([]);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);
	let successMessage = $state<string | null>(null);

	let modalMode = $state<'create' | 'edit' | null>(null);
	let editingId = $state<number | null>(null);
	let saving = $state(false);
	let name = $state('');
	let firstResponse = $state('60');
	let updateTime = $state('240');
	let solutionTime = $state('1440');

	async function loadSlas() {
		loading = true;
		errorMessage = null;
		try {
			const res = await api.get<SlaItem[]>('/api/v1/slas');
			slas = Array.isArray(res) ? res : [];
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat daftar SLA.';
		} finally {
			loading = false;
		}
	}

	function openCreateModal() {
		modalMode = 'create';
		editingId = null;
		name = '';
		firstResponse = '60';
		updateTime = '240';
		solutionTime = '1440';
	}

	function openEditModal(s: SlaItem) {
		modalMode = 'edit';
		editingId = s.id;
		name = s.name ?? '';
		firstResponse = s.first_response_time != null ? String(s.first_response_time) : '';
		updateTime = s.update_time != null ? String(s.update_time) : '';
		solutionTime = s.solution_time != null ? String(s.solution_time) : '';
	}

	async function handleSave(event: SubmitEvent) {
		event.preventDefault();
		if (!name.trim()) return;
		saving = true;
		errorMessage = null;
		successMessage = null;
		try {
			const payload = {
				name: name.trim(),
				first_response_time: firstResponse ? Number(firstResponse) : null,
				update_time: updateTime ? Number(updateTime) : null,
				solution_time: solutionTime ? Number(solutionTime) : null,
				condition: {}
			};
			if (modalMode === 'create') {
				await api.post('/api/v1/slas', payload);
				successMessage = 'Aturan SLA berhasil ditambahkan.';
			} else if (modalMode === 'edit' && editingId !== null) {
				await api.put(`/api/v1/slas/${editingId}`, payload);
				successMessage = 'Aturan SLA berhasil diperbarui.';
			}
			modalMode = null;
			editingId = null;
			await loadSlas();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan aturan SLA.';
		} finally {
			saving = false;
		}
	}

	async function deleteSla(id: number) {
		try {
			await api.delete(`/api/v1/slas/${id}`);
			slas = slas.filter((s) => s.id !== id);
			successMessage = 'Aturan SLA dihapus.';
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menghapus SLA.';
		}
	}

	function fmtMinutes(min?: number | null): string {
		if (!min) return '-';
		if (min < 60) return `${min} menit`;
		return `${(min / 60).toFixed(1)} jam`;
	}

	onMount(() => {
		void loadSlas();
	});
</script>

<svelte:head>
	<title>Pengaturan SLAs — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-4">
	<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-xl font-bold tracking-tight">SLAs Management</h2>
			<p class="text-sm text-muted-foreground">Aturan target waktu tanggap dan penyelesaian tiket.</p>
		</div>
		<div class="flex shrink-0 flex-wrap items-center gap-2">
			<Button variant="outline" size="sm" class="shrink-0 whitespace-nowrap" onclick={loadSlas} disabled={loading}>
				<RefreshCw class="mr-2 size-3.5 {loading ? 'animate-spin' : ''}" />
				Refresh
			</Button>
			<Button size="sm" class="shrink-0 whitespace-nowrap" onclick={openCreateModal}>
				<Plus class="mr-2 size-4" />
				Tambah SLA
			</Button>
		</div>
	</div>

	{#if errorMessage}
		<div class="flex items-center gap-2 rounded-md border border-destructive/30 bg-destructive/10 p-3 text-sm text-destructive">
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	{#if successMessage}
		<div class="flex items-center gap-2 rounded-md border border-emerald-500/30 bg-emerald-500/10 p-3 text-sm text-emerald-700 dark:text-emerald-300">
			<CheckCircle2 class="size-4 shrink-0" />
			<span>{successMessage}</span>
		</div>
	{/if}

	{#if loading}
		<div class="grid gap-4 @xl:grid-cols-2">
			{#each [1, 2] as item (item)}
				<Card.Root>
					<Card.Header><Skeleton class="h-5 w-40" /></Card.Header>
					<Card.Content class="space-y-2">
						<Skeleton class="h-4 w-full" />
						<Skeleton class="h-4 w-full" />
						<Skeleton class="h-4 w-2/3" />
					</Card.Content>
				</Card.Root>
			{/each}
		</div>
	{:else if slas.length === 0}
		<Card.Root>
			<Card.Content class="flex flex-col items-center gap-2 py-10 text-center">
				<Clock class="size-8 text-muted-foreground" />
				<p class="text-sm font-medium">Belum ada aturan SLA</p>
			</Card.Content>
		</Card.Root>
	{:else}
		<div class="animate-brisk-fade-up grid gap-4 @xl:grid-cols-2">
			{#each slas as s (s.id)}
				<Card.Root>
					<Card.Header class="flex flex-row items-center justify-between pb-2">
						<Card.Title class="text-base">{s.name}</Card.Title>
						<div class="flex gap-1">
							<Button variant="ghost" size="icon" onclick={() => openEditModal(s)} aria-label="Edit SLA">
								<Pencil class="size-4" />
							</Button>
							<Button variant="ghost" size="icon" onclick={() => deleteSla(s.id)} aria-label="Hapus SLA">
								<Trash2 class="size-4 text-destructive" />
							</Button>
						</div>
					</Card.Header>
					<Card.Content class="space-y-1.5 text-sm">
						<div class="flex justify-between">
							<span class="text-muted-foreground">First Response</span>
							<span class="font-medium">{fmtMinutes(s.first_response_time)}</span>
						</div>
						<div class="flex justify-between">
							<span class="text-muted-foreground">Update Time</span>
							<span class="font-medium">{fmtMinutes(s.update_time)}</span>
						</div>
						<div class="flex justify-between">
							<span class="text-muted-foreground">Solution Time</span>
							<span class="font-medium">{fmtMinutes(s.solution_time)}</span>
						</div>
					</Card.Content>
				</Card.Root>
			{/each}
		</div>
	{/if}
</div>

{#if modalMode}
	<div class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
		<Card.Root class="w-full max-w-md">
			<Card.Header class="flex flex-row items-center justify-between">
				<Card.Title>{modalMode === 'create' ? 'Tambah Aturan SLA' : `Edit SLA: ${name}`}</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (modalMode = null)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleSave} class="space-y-3">
					<div class="space-y-1">
						<Label for="sla-name">Nama SLA</Label>
						<Input id="sla-name" bind:value={name} required placeholder="Contoh: SLA Prioritas Tinggi" disabled={saving} />
					</div>
					<div class="grid grid-cols-3 gap-2">
						<div class="space-y-1">
							<Label for="sla-fr">Respon (mnt)</Label>
							<Input id="sla-fr" type="number" bind:value={firstResponse} disabled={saving} />
						</div>
						<div class="space-y-1">
							<Label for="sla-up">Update (mnt)</Label>
							<Input id="sla-up" type="number" bind:value={updateTime} disabled={saving} />
						</div>
						<div class="space-y-1">
							<Label for="sla-sol">Selesai (mnt)</Label>
							<Input id="sla-sol" type="number" bind:value={solutionTime} disabled={saving} />
						</div>
					</div>
					<div class="flex justify-end gap-2 pt-2">
						<Button type="button" variant="outline" onclick={() => (modalMode = null)} disabled={saving}>Batal</Button>
						<Button type="submit" disabled={saving}>{saving ? 'Menyimpan...' : 'Simpan'}</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>
	</div>
{/if}
