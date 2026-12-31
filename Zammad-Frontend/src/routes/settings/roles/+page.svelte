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
	import { Plus, RefreshCw, AlertCircle, X, Pencil, Search } from '@lucide/svelte';
	import { toast } from '#lib/stores/toast.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';

	interface RoleItem {
		id: number;
		name: string;
		note?: string | null;
		active: boolean;
		default_at_signup?: boolean;
		permission_ids?: number[];
	}

	interface PermissionItem {
		id: number;
		name: string;
		label: string;
		description?: string | null;
		active?: boolean;
	}

	let roles = $state<RoleItem[]>([]);
	let permissions = $state<PermissionItem[]>([]);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);

	// Modal State (shared for Create & Edit)
	let modalMode = $state<'create' | 'edit' | null>(null);
	let editingRoleId = $state<number | null>(null);
	let saving = $state(false);
	let formName = $state('');
	let formNote = $state('');
	let formDefaultSignup = $state(false);
	let formActive = $state(true);
	let formPermissionIds = $state<number[]>([]);
	let permSearch = $state('');

	async function loadData() {
		loading = true;
		errorMessage = null;
		try {
			const [rRes, pRes] = await Promise.all([
				api.get<RoleItem[]>('/api/v1/roles'),
				api.get<PermissionItem[]>('/api/v1/permissions')
			]);
			roles = Array.isArray(rRes) ? rRes : [];
			permissions = Array.isArray(pRes)
				? pRes.filter((p) => p.active !== false).sort((a, b) => a.id - b.id)
				: [];
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat data roles.';
		} finally {
			loading = false;
		}
	}

	function openCreateModal() {
		modalMode = 'create';
		editingRoleId = null;
		formName = '';
		formNote = '';
		formDefaultSignup = false;
		formActive = true;
		formPermissionIds = [];
		permSearch = '';
		errorMessage = null;
	}

	function openEditModal(r: RoleItem) {
		modalMode = 'edit';
		editingRoleId = r.id;
		formName = r.name ?? '';
		formNote = r.note ?? '';
		formDefaultSignup = r.default_at_signup ?? false;
		formActive = r.active;
		formPermissionIds = [...(r.permission_ids ?? [])];
		permSearch = '';
		errorMessage = null;
	}

	function closeModal() {
		modalMode = null;
		editingRoleId = null;
	}

	function togglePermission(id: number) {
		if (formPermissionIds.includes(id)) {
			formPermissionIds = formPermissionIds.filter((pid) => pid !== id);
		} else {
			formPermissionIds = [...formPermissionIds, id];
		}
	}

	const filteredPermissions = $derived.by(() => {
		const q = permSearch.trim().toLowerCase();
		if (!q) return permissions;
		return permissions.filter(
			(p) =>
				(p.name ?? '').toLowerCase().includes(q) ||
				(p.label ?? '').toLowerCase().includes(q) ||
				(p.description ?? '').toLowerCase().includes(q)
		);
	});

	async function handleSave(event: SubmitEvent) {
		event.preventDefault();
		if (!formName.trim()) return;

		saving = true;
		errorMessage = null;
		try {
			const payload = {
				name: formName.trim(),
				note: formNote.trim(),
				default_at_signup: formDefaultSignup,
				active: formActive,
				permission_ids: formPermissionIds
			};

			if (modalMode === 'create') {
				await api.post('/api/v1/roles', payload);
				toast.success('Role baru berhasil ditambahkan.');
			} else if (modalMode === 'edit' && editingRoleId !== null) {
				await api.put(`/api/v1/roles/${editingRoleId}`, payload);
				toast.success('Role dan hak akses berhasil diperbarui.');
			}

			closeModal();
			await loadData();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan role.';
		} finally {
			saving = false;
		}
	}

	async function toggleActive(r: RoleItem) {
		errorMessage = null;
		try {
			await api.put(`/api/v1/roles/${r.id}`, { active: !r.active });
			r.active = !r.active;
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengubah status role.';
		}
	}

	onMount(() => {
		void loadData();
	});
</script>

<svelte:head>
	<title>Pengaturan Roles — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-4">
	<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-xl font-bold tracking-tight">{i18n.locale === 'id' ? 'Manajemen Role' : 'Roles Management'}</h2>
			<p class="text-sm text-muted-foreground">{i18n.locale === 'id' ? 'Kelola peran dan hak akses pengguna di sistem.' : 'Manage system roles and access permissions.'}</p>
		</div>
		<div class="flex shrink-0 flex-wrap items-center gap-2">
			<Button variant="outline" size="sm" class="shrink-0 whitespace-nowrap" onclick={loadData} disabled={loading}>
				<RefreshCw class="mr-2 size-3.5 {loading ? 'animate-spin' : ''}" />
				{i18n.locale === 'id' ? 'Muat Ulang' : 'Refresh'}
			</Button>
			<Button size="sm" class="shrink-0 whitespace-nowrap" onclick={openCreateModal}>
				<Plus class="mr-2 size-4" />
				{i18n.locale === 'id' ? 'Tambah Role' : 'Add Role'}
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
							<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Nama Role' : 'Role Name'}</th>
							<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Keterangan' : 'Description'}</th>
							<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Hak Akses' : 'Permissions'}</th>
							<th class="py-2 pr-4">Status</th>
							<th class="py-2 text-right">{i18n.locale === 'id' ? 'Aksi' : 'Actions'}</th>
						</tr>
					</thead>
					<tbody class="divide-y">
						{#if loading}
							{#each [1, 2, 3] as r (r)}
								<tr><td colspan="6" class="py-2.5"><Skeleton class="h-6 w-full" /></td></tr>
							{/each}
						{:else if roles.length === 0}
							<tr><td colspan="6" class="py-8 text-center text-muted-foreground">{i18n.locale === 'id' ? 'Belum ada role.' : 'No roles yet.'}</td></tr>
						{:else}
							{#each roles as r, idx (r.id)}
								<tr class="animate-brisk-fade-up hover:bg-muted/40">
									<td class="py-2.5 pr-3 font-mono text-xs whitespace-nowrap text-muted-foreground">{idx + 1}</td>
									<td class="py-2.5 pr-4 font-medium">{r.name}</td>
									<td class="py-2.5 pr-4 text-xs text-muted-foreground">{r.note || '-'}</td>
									<td class="py-2.5 pr-4 whitespace-nowrap">
										<Badge variant="secondary">{r.permission_ids?.length ?? 0} {i18n.locale === 'id' ? 'izin' : 'permissions'}</Badge>
									</td>
									<td class="py-2.5 pr-4 whitespace-nowrap">
										<Badge variant={r.active ? 'default' : 'outline'}>
											{r.active ? (i18n.locale === 'id' ? 'Aktif' : 'Active') : (i18n.locale === 'id' ? 'Nonaktif' : 'Inactive')}
										</Badge>
									</td>
									<td class="py-2.5 text-right whitespace-nowrap">
										<div class="flex shrink-0 justify-end gap-1.5">
											<Button variant="outline" size="sm" onclick={() => openEditModal(r)}>
												<Pencil class="mr-1.5 size-3.5" />
												Edit
											</Button>
											<Button variant="outline" size="sm" onclick={() => toggleActive(r)}>
												{r.active ? (i18n.locale === 'id' ? 'Nonaktifkan' : 'Deactivate') : (i18n.locale === 'id' ? 'Aktifkan' : 'Activate')}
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
		<div transition:scale={{ start: 0.95, duration: 200, easing: cubicOut }} class="w-full max-w-2xl">
			<Card.Root class="flex max-h-[90vh] w-full flex-col overflow-hidden shadow-xl">
			<Card.Header class="flex shrink-0 flex-row items-center justify-between border-b">
				<Card.Title>
					{modalMode === 'create' ? 'Tambah Role Baru' : `Edit Role: ${formName}`}
				</Card.Title>
				<Button variant="ghost" size="icon" onclick={closeModal}>
					<X class="size-4" />
				</Button>
			</Card.Header>

			<form onsubmit={handleSave} class="flex min-h-0 flex-1 flex-col">
				<Card.Content class="flex-1 space-y-4 overflow-y-auto pt-4">
					<div class="grid gap-3 sm:grid-cols-2">
						<div class="space-y-1">
							<Label for="role-name">{i18n.locale === 'id' ? 'Nama Role' : 'Role Name'}</Label>
							<Input id="role-name" bind:value={formName} required disabled={saving} />
						</div>
						<div class="space-y-1">
							<Label for="role-note">{i18n.locale === 'id' ? 'Keterangan' : 'Description'}</Label>
							<Input id="role-note" bind:value={formNote} placeholder="Deskripsi singkat..." disabled={saving} />
						</div>
					</div>

					<div class="flex flex-wrap gap-6">
						<label class="flex cursor-pointer items-center gap-2 text-sm">
							<input
								type="checkbox"
								bind:checked={formDefaultSignup}
								disabled={saving}
								class="size-4 rounded border-input accent-primary"
							/>
							<span>Default saat pendaftaran (Signup)</span>
						</label>
						<label class="flex cursor-pointer items-center gap-2 text-sm">
							<input
								type="checkbox"
								bind:checked={formActive}
								disabled={saving}
								class="size-4 rounded border-input accent-primary"
							/>
							<span>Role Aktif</span>
						</label>
					</div>

					<div class="space-y-2">
						<div class="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
							<Label>
								Permissions ({formPermissionIds.length} dipilih)
							</Label>
							<div class="flex items-center gap-2">
								<div class="relative w-48">
									<Search class="absolute top-2 left-2.5 size-3.5 text-muted-foreground" />
									<Input
										type="text"
										bind:value={permSearch}
										placeholder="Cari hak akses..."
										class="h-8 pl-8 text-xs"
									/>
								</div>
								<Button
									type="button"
									variant="outline"
									size="sm"
									class="h-8 text-xs"
									onclick={() => (formPermissionIds = permissions.map((p) => p.id))}
								>
									Pilih Semua
								</Button>
								<Button
									type="button"
									variant="outline"
									size="sm"
									class="h-8 text-xs"
									onclick={() => (formPermissionIds = [])}
								>
									Kosongkan
								</Button>
							</div>
						</div>

						<div class="max-h-72 divide-y overflow-y-auto rounded-lg border bg-muted/20 p-2">
							{#each filteredPermissions as perm (perm.id)}
								{@const isChild = perm.name.includes('.')}
								<label
									class="flex cursor-pointer items-start gap-2.5 rounded-md px-2 py-2 transition-colors hover:bg-muted/60 {isChild
										? 'pl-7'
										: ''}"
								>
									<input
										type="checkbox"
										checked={formPermissionIds.includes(perm.id)}
										onchange={() => togglePermission(perm.id)}
										disabled={saving}
										class="mt-0.5 size-4 shrink-0 rounded border-input accent-primary"
									/>
									<div class="min-w-0 flex-1">
										<div class="text-sm leading-snug {isChild ? 'font-medium' : 'font-semibold'}">
											{perm.label}
											<span class="ml-1 font-mono text-[11px] font-normal text-muted-foreground">
												({perm.name})
											</span>
										</div>
										{#if perm.description}
											<p class="text-xs text-muted-foreground">{perm.description}</p>
										{/if}
									</div>
								</label>
							{/each}
						</div>
					</div>
				</Card.Content>

				<Card.Footer class="flex shrink-0 justify-end gap-2 border-t pt-4">
					<Button type="button" variant="outline" onclick={closeModal} disabled={saving}>
						Batal
					</Button>
					<Button type="submit" disabled={saving}>
						{saving ? 'Menyimpan...' : 'Simpan Perubahan'}
					</Button>
				</Card.Footer>
			</form>
		</Card.Root>
		</div>
	</div>
{/if}
