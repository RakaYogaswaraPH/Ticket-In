<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { fade, scale } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { api, ApiError } from '#lib/api/client.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import { Plus, RefreshCw, AlertCircle, X, Pencil } from '@lucide/svelte';
	import { toast } from '#lib/stores/toast.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';

	interface OrgItem {
		id: number;
		name: string;
		domain?: string | null;
		domain_assignment?: boolean;
		shared?: boolean;
		note?: string | null;
		active: boolean;
	}

	let items = $state<OrgItem[]>([]);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);

	let modalMode = $state<'create' | 'edit' | null>(null);
	let editingId = $state<number | null>(null);
	let saving = $state(false);
	let formName = $state('');
	let formDomain = $state('');
	let formDomainAssignment = $state(false);
	let formShared = $state(true);
	let formNote = $state('');
	let formActive = $state(true);

	async function loadItems() {
		loading = true;
		errorMessage = null;
		try {
			const res = await api.get<OrgItem[]>('/api/v1/organizations?per_page=100');
			items = Array.isArray(res) ? res : [];
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat organisasi.';
		} finally {
			loading = false;
		}
	}

	function openCreateModal() {
		modalMode = 'create';
		editingId = null;
		formName = '';
		formDomain = '';
		formDomainAssignment = false;
		formShared = true;
		formNote = '';
		formActive = true;
	}

	function openEditModal(org: OrgItem) {
		modalMode = 'edit';
		editingId = org.id;
		formName = org.name ?? '';
		formDomain = org.domain ?? '';
		formDomainAssignment = org.domain_assignment ?? false;
		formShared = org.shared ?? true;
		formNote = org.note ?? '';
		formActive = org.active;
	}

	async function handleSave(event: SubmitEvent) {
		event.preventDefault();
		if (!formName.trim()) return;
		saving = true;
		errorMessage = null;
		try {
			const payload = {
				name: formName.trim(),
				domain: formDomain.trim(),
				domain_assignment: formDomainAssignment,
				shared: formShared,
				note: formNote.trim(),
				active: formActive
			};
			if (modalMode === 'create') {
				await api.post('/api/v1/organizations', payload);
				toast.success('Organisasi baru berhasil ditambahkan.');
			} else if (modalMode === 'edit' && editingId !== null) {
				await api.put(`/api/v1/organizations/${editingId}`, payload);
				toast.success('Data organisasi berhasil diperbarui.');
			}
			modalMode = null;
			editingId = null;
			await loadItems();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan organisasi.';
		} finally {
			saving = false;
		}
	}

	async function toggleActive(org: OrgItem) {
		try {
			await api.put(`/api/v1/organizations/${org.id}`, { active: !org.active });
			org.active = !org.active;
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengubah status organisasi.';
		}
	}

	onMount(() => {
		void loadItems();
	});
</script>

<svelte:head>
	<title>Pengaturan Organizations — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-4">
	<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-xl font-bold tracking-tight">Organizations</h2>
			<p class="text-sm text-muted-foreground">{i18n.locale === 'id' ? 'Daftar organisasi atau instansi pelanggan.' : 'List of customer organizations or departments.'}</p>
		</div>
		<div class="flex shrink-0 flex-wrap items-center gap-2">
			<Button variant="outline" size="sm" class="shrink-0 whitespace-nowrap" onclick={loadItems} disabled={loading}>
				<RefreshCw class="mr-2 size-3.5 {loading ? 'animate-spin' : ''}" />
				Refresh
			</Button>
			<Button size="sm" class="shrink-0 whitespace-nowrap" onclick={openCreateModal}>
				<Plus class="mr-2 size-4" />
				{i18n.locale === 'id' ? 'Tambah Organisasi' : 'Add Organization'}
			</Button>
		</div>
	</div>

	{#if errorMessage}
		<div class="flex items-center gap-2 rounded-md border border-destructive/30 bg-destructive/10 p-3 text-sm text-destructive">
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	<Card.Root>
		<Card.Content class="pt-6">
			<div class="overflow-x-auto">
				<table class="w-full min-w-[580px] text-left text-sm">
					<thead class="border-b text-xs text-muted-foreground uppercase">
						<tr>
							<th class="w-12 py-2 pr-3">{i18n.locale === 'id' ? 'No.' : '#'}</th>
							<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Nama Organisasi' : 'Organization Name'}</th>
							<th class="py-2 pr-4">Domain</th>
							<th class="py-2 pr-4">Shared</th>
							<th class="py-2 pr-4">Status</th>
							<th class="py-2 text-right">{i18n.locale === 'id' ? 'Aksi' : 'Actions'}</th>
						</tr>
					</thead>
					<tbody class="divide-y">
						{#if loading}
							{#each [1, 2, 3] as r (r)}
								<tr><td colspan="6" class="py-2.5"><Skeleton class="h-6 w-full" /></td></tr>
							{/each}
						{:else if items.length === 0}
							<tr><td colspan="6" class="py-8 text-center text-muted-foreground">{i18n.locale === 'id' ? 'Belum ada organisasi.' : 'No organizations yet.'}</td></tr>
						{:else}
							{#each items as org, idx (org.id)}
								<tr class="animate-brisk-fade-up hover:bg-muted/40">
									<td class="py-2.5 pr-3 font-mono text-xs whitespace-nowrap text-muted-foreground">{idx + 1}</td>
									<td class="py-2.5 pr-4 font-medium">{org.name}</td>
									<td class="py-2.5 pr-4 text-xs text-muted-foreground">{org.domain || '-'}</td>
									<td class="py-2.5 pr-4 text-xs whitespace-nowrap">{org.shared ? (i18n.locale === 'id' ? 'Ya' : 'Yes') : (i18n.locale === 'id' ? 'Tidak' : 'No')}</td>
									<td class="py-2.5 pr-4 whitespace-nowrap">
										<Badge variant={org.active ? 'default' : 'outline'}>
											{org.active ? (i18n.locale === 'id' ? 'Aktif' : 'Active') : (i18n.locale === 'id' ? 'Nonaktif' : 'Inactive')}
										</Badge>
									</td>
									<td class="py-2.5 text-right whitespace-nowrap">
										<div class="flex shrink-0 justify-end gap-1.5">
											<Button variant="outline" size="sm" onclick={() => openEditModal(org)}>
												<Pencil class="mr-1.5 size-3.5" />
												Edit
											</Button>
											<Button variant="outline" size="sm" onclick={() => toggleActive(org)}>
												{org.active ? (i18n.locale === 'id' ? 'Nonaktifkan' : 'Deactivate') : (i18n.locale === 'id' ? 'Aktifkan' : 'Activate')}
											</Button>
										</div>
									</td>
								</tr>
							{/each}
						{/if}
					</tbody>
				</table>
			</div>
		</Card.Content>
	</Card.Root>
</div>

{#if modalMode}
	<div
		transition:fade={{ duration: 180 }}
		class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-[2px]"
	>
		<div transition:scale={{ start: 0.95, duration: 200, easing: cubicOut }} class="w-full max-w-md">
			<Card.Root class="w-full shadow-xl">
			<Card.Header class="flex flex-row items-center justify-between">
				<Card.Title>{modalMode === 'create' ? 'Tambah Organisasi' : `Edit Organisasi: ${formName}`}</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (modalMode = null)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleSave} class="space-y-3">
					<div class="space-y-1">
						<Label for="oname">{i18n.locale === 'id' ? 'Nama Organisasi' : 'Organization Name'}</Label>
						<Input id="oname" bind:value={formName} required disabled={saving} />
					</div>
					<div class="space-y-1">
						<Label for="odomain">Domain Email (opsional)</Label>
						<Input id="odomain" bind:value={formDomain} placeholder="contoh.go.id" disabled={saving} />
					</div>
					<div class="space-y-1">
						<Label for="onote">{i18n.locale === 'id' ? 'Catatan' : 'Note'}</Label>
						<Input id="onote" bind:value={formNote} disabled={saving} />
					</div>
					<div class="space-y-2 pt-1">
						<label class="flex cursor-pointer items-center gap-2 text-sm">
							<input type="checkbox" bind:checked={formShared} disabled={saving} class="size-4 accent-primary" />
							<span>Shared Organization (anggota bisa melihat tiket satu sama lain)</span>
						</label>
						<label class="flex cursor-pointer items-center gap-2 text-sm">
							<input type="checkbox" bind:checked={formDomainAssignment} disabled={saving} class="size-4 accent-primary" />
							<span>Domain Assignment otomatis</span>
						</label>
						<label class="flex cursor-pointer items-center gap-2 text-sm">
							<input type="checkbox" bind:checked={formActive} disabled={saving} class="size-4 accent-primary" />
							<span>Organisasi Aktif</span>
						</label>
					</div>
					<div class="flex justify-end gap-2 pt-2">
						<Button type="button" variant="outline" onclick={() => (modalMode = null)} disabled={saving}>{i18n.locale === 'id' ? 'Batal' : 'Cancel'}</Button>
						<Button type="submit" disabled={saving}>{saving ? 'Menyimpan...' : 'Simpan'}</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>
		</div>
	</div>
{/if}
