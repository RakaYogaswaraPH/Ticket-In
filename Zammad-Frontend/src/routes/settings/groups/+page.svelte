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
	import { Plus, RefreshCw, AlertCircle, X, Pencil, Trash2 } from '@lucide/svelte';
	import { toast } from '#lib/stores/toast.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';

	interface GroupItem {
		id: number;
		name: string;
		parent_id?: number | null;
		assignment_timeout?: number | null;
		follow_up_possible?: string;
		follow_up_assignment?: boolean;
		note?: string | null;
		active: boolean;
	}

	let groups = $state<GroupItem[]>([]);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);

	// Create Modal
	let showCreate = $state(false);
	let creating = $state(false);
	let newName = $state('');
	let newNote = $state('');

	// Edit Modal
	let editingGroup = $state<GroupItem | null>(null);
	let savingEdit = $state(false);
	let editName = $state('');
	let editParentId = $state('');
	let editAssignmentTimeout = $state('');
	let editFollowUpPossible = $state('yes');
	let editFollowUpAssignment = $state(true);
	let editNote = $state('');
	let editActive = $state(true);

	// Delete Modal
	let deletingGroup = $state<GroupItem | null>(null);
	let deleting = $state(false);

	async function loadGroups() {
		loading = true;
		errorMessage = null;
		try {
			const res = await api.get<GroupItem[]>('/api/v1/groups');
			groups = Array.isArray(res) ? res : [];
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat daftar group.';
		} finally {
			loading = false;
		}
	}

	async function handleCreate(event: SubmitEvent) {
		event.preventDefault();
		if (!newName.trim()) return;
		creating = true;
		errorMessage = null;
		try {
			await api.post('/api/v1/groups', {
				name: newName.trim(),
				note: newNote.trim(),
				active: true
			});
			showCreate = false;
			newName = '';
			newNote = '';
			toast.success('Group baru berhasil ditambahkan.');
			await loadGroups();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal membuat group.';
		} finally {
			creating = false;
		}
	}

	function openEditModal(g: GroupItem) {
		editingGroup = g;
		editName = g.name ?? '';
		editParentId = g.parent_id ? String(g.parent_id) : '';
		editAssignmentTimeout = g.assignment_timeout != null ? String(g.assignment_timeout) : '';
		editFollowUpPossible = g.follow_up_possible ?? 'yes';
		editFollowUpAssignment = g.follow_up_assignment ?? true;
		editNote = g.note ?? '';
		editActive = g.active;
		errorMessage = null;
	}

	async function handleSaveEdit(event: SubmitEvent) {
		event.preventDefault();
		if (!editingGroup || !editName.trim()) return;

		savingEdit = true;
		errorMessage = null;
		try {
			await api.put(`/api/v1/groups/${editingGroup.id}`, {
				name: editName.trim(),
				parent_id: editParentId ? Number(editParentId) : null,
				assignment_timeout: editAssignmentTimeout ? Number(editAssignmentTimeout) : null,
				follow_up_possible: editFollowUpPossible,
				follow_up_assignment: editFollowUpAssignment,
				note: editNote.trim(),
				active: editActive
			});
			editingGroup = null;
			toast.success('Data group berhasil diperbarui.');
			await loadGroups();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memperbarui group.';
		} finally {
			savingEdit = false;
		}
	}

	async function toggleActive(g: GroupItem) {
		errorMessage = null;
		try {
			await api.put(`/api/v1/groups/${g.id}`, { active: !g.active });
			g.active = !g.active;
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengubah status group.';
		}
	}

	async function handleDelete() {
		if (!deletingGroup) return;
		deleting = true;
		errorMessage = null;
		try {
			await api.delete(`/api/v1/groups/${deletingGroup.id}`);
			const name = deletingGroup.name;
			deletingGroup = null;
			toast.success(
				i18n.locale === 'id' ? `Group "${name}" berhasil dihapus.` : `Group "${name}" deleted.`
			);
			await loadGroups();
		} catch (err) {
			deletingGroup = null;
			errorMessage =
				err instanceof ApiError
					? err.message
					: i18n.locale === 'id'
						? 'Gagal menghapus group. Pastikan tidak ada tiket yang masih menggunakan group ini.'
						: 'Failed to delete group. Make sure no tickets are still assigned to it.';
		} finally {
			deleting = false;
		}
	}

	onMount(() => {
		void loadGroups();
	});
</script>

<svelte:head>
	<title>Pengaturan Groups — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-4">
	<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-xl font-bold tracking-tight">{i18n.locale === 'id' ? 'Manajemen Group' : 'Groups Management'}</h2>
			<p class="text-sm text-muted-foreground">{i18n.locale === 'id' ? 'Kelola unit/departemen penanganan tiket.' : 'Manage ticket handling teams and departments.'}</p>
		</div>
		<div class="flex shrink-0 flex-wrap items-center gap-2">
			<Button variant="outline" size="sm" class="shrink-0 whitespace-nowrap" onclick={loadGroups} disabled={loading}>
				<RefreshCw class="mr-2 size-3.5 {loading ? 'animate-spin' : ''}" />
				{i18n.locale === 'id' ? 'Muat Ulang' : 'Refresh'}
			</Button>
			<Button size="sm" class="shrink-0 whitespace-nowrap" onclick={() => (showCreate = true)}>
				<Plus class="mr-2 size-4" />
				{i18n.locale === 'id' ? 'Tambah Group' : 'Add Group'}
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
				<table class="w-full min-w-[540px] text-left text-sm">
					<thead class="border-b text-xs text-muted-foreground uppercase">
						<tr>
							<th class="w-12 py-2 pr-3">{i18n.locale === 'id' ? 'No.' : '#'}</th>
							<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Nama Group' : 'Group Name'}</th>
							<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Catatan' : 'Note'}</th>
							<th class="py-2 pr-4">Status</th>
							<th class="py-2 text-right">{i18n.locale === 'id' ? 'Aksi' : 'Actions'}</th>
						</tr>
					</thead>
					<tbody class="divide-y">
						{#if loading}
							{#each [1, 2, 3] as r (r)}
								<tr><td colspan="5" class="py-2.5"><Skeleton class="h-6 w-full" /></td></tr>
							{/each}
						{:else if groups.length === 0}
							<tr><td colspan="5" class="py-8 text-center text-muted-foreground">{i18n.locale === 'id' ? 'Belum ada group.' : 'No groups yet.'}</td></tr>
						{:else}
							{#each groups as g, idx (g.id)}
								<tr class="animate-brisk-fade-up hover:bg-muted/40">
									<td class="py-2.5 pr-3 font-mono text-xs whitespace-nowrap text-muted-foreground">{idx + 1}</td>
									<td class="py-2.5 pr-4 font-medium">{g.name}</td>
									<td class="py-2.5 pr-4 text-xs text-muted-foreground">{g.note || '-'}</td>
									<td class="py-2.5 pr-4 whitespace-nowrap">
										<Badge variant={g.active ? 'default' : 'outline'}>
											{g.active ? (i18n.locale === 'id' ? 'Aktif' : 'Active') : (i18n.locale === 'id' ? 'Nonaktif' : 'Inactive')}
										</Badge>
									</td>
									<td class="py-2.5 text-right whitespace-nowrap">
										<div class="flex shrink-0 justify-end gap-1.5">
											<Button variant="outline" size="sm" onclick={() => openEditModal(g)}>
												<Pencil class="mr-1.5 size-3.5" />
												Edit
											</Button>
											<Button variant="outline" size="sm" onclick={() => toggleActive(g)}>
												{g.active ? (i18n.locale === 'id' ? 'Nonaktifkan' : 'Deactivate') : (i18n.locale === 'id' ? 'Aktifkan' : 'Activate')}
											</Button>
											<Button
												variant="outline"
												size="sm"
												class="text-destructive hover:border-destructive/40 hover:bg-destructive/10 hover:text-destructive"
												aria-label={i18n.locale === 'id' ? `Hapus group ${g.name}` : `Delete group ${g.name}`}
												onclick={() => {
													errorMessage = null;
													deletingGroup = g;
												}}
											>
												<Trash2 class="mr-1.5 size-3.5" />
												{i18n.locale === 'id' ? 'Hapus' : 'Delete'}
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

{#if showCreate}
	<div
		transition:fade={{ duration: 180 }}
		class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-[2px]"
	>
		<div transition:scale={{ start: 0.95, duration: 200, easing: cubicOut }} class="w-full max-w-md">
			<Card.Root class="w-full shadow-xl">
			<Card.Header class="flex flex-row items-center justify-between">
				<Card.Title>{i18n.locale === 'id' ? 'Tambah Group Baru' : 'Add New Group'}</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (showCreate = false)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleCreate} class="space-y-3">
					<div class="space-y-1">
						<Label for="gname">{i18n.locale === 'id' ? 'Nama Group' : 'Group Name'}</Label>
						<Input id="gname" bind:value={newName} required placeholder="Contoh: Jaringan & Server" />
					</div>
					<div class="space-y-1">
						<Label for="gnote">{i18n.locale === 'id' ? 'Catatan' : 'Note'}</Label>
						<Input id="gnote" bind:value={newNote} placeholder="Deskripsi singkat..." />
					</div>
					<div class="flex justify-end gap-2 pt-2">
						<Button type="button" variant="outline" onclick={() => (showCreate = false)}>{i18n.locale === 'id' ? 'Batal' : 'Cancel'}</Button>
						<Button type="submit" disabled={creating}>{creating ? 'Menyimpan...' : 'Simpan'}</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>
		</div>
	</div>
{/if}

{#if editingGroup}
	<div
		transition:fade={{ duration: 180 }}
		class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-[2px]"
	>
		<div transition:scale={{ start: 0.95, duration: 200, easing: cubicOut }} class="w-full max-w-md">
			<Card.Root class="w-full shadow-xl">
			<Card.Header class="flex flex-row items-center justify-between">
				<Card.Title>Edit Group: {editingGroup.name}</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (editingGroup = null)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleSaveEdit} class="space-y-3">
					<div class="space-y-1">
						<Label for="eg-name">{i18n.locale === 'id' ? 'Nama Group' : 'Group Name'}</Label>
						<Input id="eg-name" bind:value={editName} required disabled={savingEdit} />
					</div>

					<div class="space-y-1">
						<Label for="eg-parent">Parent Group</Label>
						<select
							id="eg-parent"
							bind:value={editParentId}
							disabled={savingEdit}
							class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
						>
							<option value="">-</option>
							{#each groups.filter((item) => item.id !== editingGroup?.id) as item (item.id)}
								<option value={String(item.id)}>{item.name}</option>
							{/each}
						</select>
					</div>

					<div class="space-y-1">
						<Label for="eg-timeout">Assignment Timeout (menit, opsional)</Label>
						<Input
							id="eg-timeout"
							type="number"
							min="0"
							bind:value={editAssignmentTimeout}
							placeholder="Kosongkan jika tidak dibatasi"
							disabled={savingEdit}
						/>
					</div>

					<div class="grid grid-cols-2 gap-3">
						<div class="space-y-1">
							<Label for="eg-followup">Follow-up Possible</Label>
							<select
								id="eg-followup"
								bind:value={editFollowUpPossible}
								disabled={savingEdit}
								class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
							>
								<option value="yes">Yes</option>
								<option value="new_ticket">Do not reopen (new ticket)</option>
								<option value="new_ticket_after_certain_time">After certain time</option>
							</select>
						</div>

						<div class="space-y-1">
							<Label for="eg-assign">Assign Follow-ups</Label>
							<select
								id="eg-assign"
								value={editFollowUpAssignment ? 'true' : 'false'}
								onchange={(e) => (editFollowUpAssignment = e.currentTarget.value === 'true')}
								disabled={savingEdit}
								class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
							>
								<option value="true">Yes</option>
								<option value="false">No</option>
							</select>
						</div>
					</div>

					<div class="space-y-1">
						<Label for="eg-note">{i18n.locale === 'id' ? 'Catatan' : 'Note'}</Label>
						<Input id="eg-note" bind:value={editNote} placeholder="Deskripsi singkat..." disabled={savingEdit} />
					</div>

					<label class="flex cursor-pointer items-center gap-2 text-sm">
						<input
							type="checkbox"
							bind:checked={editActive}
							disabled={savingEdit}
							class="size-4 rounded border-input accent-primary"
						/>
						<span>Group Aktif</span>
					</label>

					<div class="flex justify-end gap-2 pt-2">
						<Button type="button" variant="outline" onclick={() => (editingGroup = null)} disabled={savingEdit}>
							Batal
						</Button>
						<Button type="submit" disabled={savingEdit}>
							{savingEdit ? 'Menyimpan...' : 'Simpan Perubahan'}
						</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>
		</div>
	</div>
{/if}

{#if deletingGroup}
	<div
		transition:fade={{ duration: 180 }}
		class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-[2px]"
	>
		<div transition:scale={{ start: 0.95, duration: 200, easing: cubicOut }} class="w-full max-w-md">
			<Card.Root class="w-full shadow-xl">
				<Card.Header class="flex flex-row items-center justify-between">
					<Card.Title class="text-base text-destructive">
						{i18n.locale === 'id' ? 'Hapus Group' : 'Delete Group'}
					</Card.Title>
					<Button variant="ghost" size="icon" onclick={() => (deletingGroup = null)} disabled={deleting}>
						<X class="size-4" />
					</Button>
				</Card.Header>
				<Card.Content class="space-y-4">
					<p class="text-sm text-muted-foreground">
						{#if i18n.locale === 'id'}
							Yakin ingin menghapus group <strong class="text-foreground">{deletingGroup.name}</strong>? Tindakan ini tidak dapat dibatalkan.
						{:else}
							Are you sure you want to delete group <strong class="text-foreground">{deletingGroup.name}</strong>? This action cannot be undone.
						{/if}
					</p>
					<div class="flex justify-end gap-2">
						<Button type="button" variant="outline" onclick={() => (deletingGroup = null)} disabled={deleting}>
							{i18n.locale === 'id' ? 'Batal' : 'Cancel'}
						</Button>
						<Button type="button" variant="destructive" onclick={handleDelete} disabled={deleting}>
							{deleting
								? i18n.locale === 'id'
									? 'Menghapus...'
									: 'Deleting...'
								: i18n.locale === 'id'
									? 'Ya, Hapus'
									: 'Yes, Delete'}
						</Button>
					</div>
				</Card.Content>
			</Card.Root>
		</div>
	</div>
{/if}
