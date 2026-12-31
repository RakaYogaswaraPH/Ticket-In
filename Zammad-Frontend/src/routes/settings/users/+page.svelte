<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { fade, scale } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { api, ApiError } from '#lib/api/client.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { toast } from '#lib/stores/toast.svelte.js';
	import type { ZammadRole, ZammadUser } from '#lib/types/zammad.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import {
		Plus,
		Search,
		RefreshCw,
		AlertCircle,
		X,
		Pencil,
		Trash2
	} from '@lucide/svelte';

	let users = $state<ZammadUser[]>([]);
	let roles = $state<ZammadRole[]>([]);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);
	let search = $state('');
	let roleFilter = $state<'all' | 'Admin' | 'Agent' | 'Customer'>('all');

	// Create User Modal
	let showCreate = $state(false);
	let creating = $state(false);
	let formFirstname = $state('');
	let formLastname = $state('');
	let formEmail = $state('');
	let formLogin = $state('');
	let formPassword = $state('');
	let formRoleName = $state<'Agent' | 'Customer' | 'Admin'>('Agent');

	// Edit User Modal
	let editingUser = $state<ZammadUser | null>(null);
	let savingEdit = $state(false);
	let editFirstname = $state('');
	let editLastname = $state('');
	let editEmail = $state('');
	let editLogin = $state('');
	let editPassword = $state('');
	let editRoleIds = $state<number[]>([]);
	let editActive = $state(true);

	async function loadData() {
		loading = true;
		errorMessage = null;
		try {
			const [uRes, rRes] = await Promise.all([
				api.get<ZammadUser[]>('/api/v1/users?per_page=100'),
				api.get<ZammadRole[]>('/api/v1/roles')
			]);
			users = Array.isArray(uRes) ? uRes.filter((u) => u.id !== 1) : [];
			roles = Array.isArray(rRes) ? rRes : [];
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat daftar pengguna.';
		} finally {
			loading = false;
		}
	}

	function userRoleNames(u: ZammadUser): string[] {
		return (u.role_ids ?? [])
			.map((id) => roles.find((r) => r.id === id)?.name)
			.filter((n): n is string => Boolean(n));
	}

	const filteredUsers = $derived.by(() => {
		const q = search.trim().toLowerCase();
		return users.filter((u) => {
			const rNames = userRoleNames(u);
			if (roleFilter !== 'all' && !rNames.includes(roleFilter)) return false;
			if (!q) return true;
			return (
				u.login?.toLowerCase().includes(q) ||
				u.email?.toLowerCase().includes(q) ||
				u.firstname?.toLowerCase().includes(q) ||
				u.lastname?.toLowerCase().includes(q)
			);
		});
	});

	async function handleCreateUser(event: SubmitEvent) {
		event.preventDefault();
		creating = true;
		errorMessage = null;
		try {
			const targetRole = roles.find((r) => r.name === formRoleName);
			await api.post('/api/v1/users', {
				firstname: formFirstname.trim(),
				lastname: formLastname.trim(),
				email: formEmail.trim(),
				login: formLogin.trim() || formEmail.trim(),
				password: formPassword,
				active: true,
				verified: true,
				role_ids: targetRole ? [targetRole.id] : []
			});
			showCreate = false;
			formFirstname = '';
			formLastname = '';
			formEmail = '';
			formLogin = '';
			formPassword = '';
			toast.success('User baru berhasil ditambahkan.');
			await loadData();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal membuat pengguna baru.';
		} finally {
			creating = false;
		}
	}

	function openEditModal(u: ZammadUser) {
		editingUser = u;
		editFirstname = u.firstname ?? '';
		editLastname = u.lastname ?? '';
		editEmail = u.email ?? '';
		editLogin = u.login ?? '';
		editPassword = '';
		editRoleIds = [...(u.role_ids ?? [])];
		editActive = u.active;
		errorMessage = null;
	}

	function toggleEditRole(roleId: number) {
		if (editRoleIds.includes(roleId)) {
			editRoleIds = editRoleIds.filter((id) => id !== roleId);
		} else {
			editRoleIds = [...editRoleIds, roleId];
		}
	}

	async function handleSaveEdit(event: SubmitEvent) {
		event.preventDefault();
		if (!editingUser) return;

		savingEdit = true;
		errorMessage = null;
		try {
			const payload: Record<string, unknown> = {
				firstname: editFirstname.trim(),
				lastname: editLastname.trim(),
				email: editEmail.trim(),
				login: editLogin.trim(),
				active: editActive,
				role_ids: editRoleIds
			};
			if (editPassword.trim()) {
				payload.password = editPassword;
			}

			await api.put(`/api/v1/users/${editingUser.id}`, payload);
			editingUser = null;
			toast.success('Data user berhasil diperbarui.');
			await loadData();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memperbarui data user.';
		} finally {
			savingEdit = false;
		}
	}

	let deletingUser = $state<ZammadUser | null>(null);
	let deleting = $state(false);

	async function handleDeleteUser() {
		if (!deletingUser) return;
		deleting = true;
		errorMessage = null;
		try {
			await api.delete(`/api/v1/admin/users/${deletingUser.id}`);
			toast.success(`User ${deletingUser.login} berhasil dihapus.`);
			deletingUser = null;
			await loadData();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menghapus user.';
		} finally {
			deleting = false;
		}
	}

	onMount(() => {
		void loadData();
	});
</script>

<svelte:head>
	<title>Pengaturan Users — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-4">
	<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-xl font-bold tracking-tight">{i18n.locale === 'id' ? 'Manajemen Pengguna' : 'Users Management'}</h2>
			<p class="text-sm text-muted-foreground">{i18n.locale === 'id' ? 'Kelola akun Admin, Agent, dan Customer.' : 'Manage Admin, Agent, and Customer accounts.'}</p>
		</div>
		<div class="flex shrink-0 flex-wrap items-center gap-2">
			<Button variant="outline" size="sm" class="shrink-0 whitespace-nowrap" onclick={loadData} disabled={loading}>
				<RefreshCw class="mr-2 size-3.5 {loading ? 'animate-spin' : ''}" />
				{i18n.locale === 'id' ? 'Muat Ulang' : 'Refresh'}
			</Button>
			<Button size="sm" class="shrink-0 whitespace-nowrap" onclick={() => (showCreate = true)}>
				<Plus class="mr-2 size-4" />
				{i18n.locale === 'id' ? 'Tambah User' : 'Add User'}
			</Button>
		</div>
	</div>

	<Card.Root>
		<Card.Content class="flex flex-col gap-3 pt-6 @2xl:flex-row @2xl:items-center @2xl:justify-between">
			<div class="flex flex-wrap gap-1.5">
				{#each ['all', 'Admin', 'Agent', 'Customer'] as r (r)}
					<Button
						size="sm"
						variant={roleFilter === r ? 'default' : 'outline'}
						onclick={() => (roleFilter = r as typeof roleFilter)}
					>
						{r === 'all' ? (i18n.locale === 'id' ? 'Semua' : 'All') : r}
					</Button>
				{/each}
			</div>
			<div class="relative w-full shrink-0 @2xl:w-68">
				<Search class="absolute top-2.5 left-3 size-4 text-muted-foreground" />
				<Input type="text" bind:value={search} placeholder={i18n.locale === 'id' ? 'Cari nama, login, email...' : 'Search name, login, email...'} class="pl-9" />
			</div>
		</Card.Content>
	</Card.Root>

	{#if errorMessage}
		<div class="flex items-center gap-2 rounded-md border border-destructive/30 bg-destructive/10 p-3 text-sm text-destructive">
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	<Card.Root>
		<Card.Content class="pt-6">
			<div class="overflow-x-auto">
				<table class="w-full min-w-[640px] text-left text-sm">
					<thead class="border-b text-xs text-muted-foreground uppercase">
						<tr>
							<th class="w-12 py-2 pr-3">{i18n.locale === 'id' ? 'No.' : '#'}</th>
							<th class="py-2 pr-4">Login</th>
							<th class="py-2 pr-4">{i18n.locale === 'id' ? 'Nama' : 'Name'}</th>
							<th class="py-2 pr-4">Email</th>
							<th class="py-2 pr-4">Role</th>
							<th class="py-2 pr-4">Status</th>
							<th class="py-2 text-left">{i18n.locale === 'id' ? 'Aksi' : 'Actions'}</th>
						</tr>
					</thead>
					<tbody class="divide-y">
						{#if loading}
							{#each [1, 2, 3, 4] as r (r)}
								<tr><td colspan="7" class="py-2.5"><Skeleton class="h-6 w-full" /></td></tr>
							{/each}
						{:else if filteredUsers.length === 0}
							<tr><td colspan="7" class="py-8 text-center text-muted-foreground">{i18n.locale === 'id' ? 'Tidak ada user.' : 'No users found.'}</td></tr>
						{:else}
							{#each filteredUsers as u, idx (u.id)}
								<tr class="animate-brisk-fade-up hover:bg-muted/40">
									<td class="py-2.5 pr-3 font-mono text-xs whitespace-nowrap text-muted-foreground">{idx + 1}</td>
									<td class="py-2.5 pr-4 font-medium whitespace-nowrap">{u.login}</td>
									<td class="py-2.5 pr-4">{[u.firstname, u.lastname].filter(Boolean).join(' ') || '-'}</td>
									<td class="py-2.5 pr-4 text-xs text-muted-foreground">{u.email || '-'}</td>
									<td class="py-2.5 pr-4">
										<div class="flex flex-wrap gap-1">
											{#each userRoleNames(u) as rn (rn)}
												<Badge variant="secondary">{rn}</Badge>
											{/each}
										</div>
									</td>
									<td class="py-2.5 pr-4 whitespace-nowrap">
										<Badge variant={u.active ? 'default' : 'outline'}>
											{u.active ? (i18n.locale === 'id' ? 'Aktif' : 'Active') : (i18n.locale === 'id' ? 'Nonaktif' : 'Inactive')}
										</Badge>
									</td>
									<td class="py-2.5 whitespace-nowrap">
										<div class="flex shrink-0 items-center gap-1.5">
											<Button variant="outline" size="sm" onclick={() => openEditModal(u)}>
												<Pencil class="mr-1.5 size-3.5" />
												Edit
											</Button>
											<Button
												variant="outline"
												size="sm"
												class="border-destructive/30 text-destructive hover:bg-destructive hover:text-white"
												onclick={() => (deletingUser = u)}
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
				<Card.Title>{i18n.locale === 'id' ? 'Tambah User Baru' : 'Add New User'}</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (showCreate = false)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleCreateUser} class="space-y-3">
					<div class="grid grid-cols-2 gap-3">
						<div class="space-y-1">
							<Label for="fn">Nama Depan</Label>
							<Input id="fn" bind:value={formFirstname} required />
						</div>
						<div class="space-y-1">
							<Label for="ln">Nama Belakang</Label>
							<Input id="ln" bind:value={formLastname} />
						</div>
					</div>
					<div class="space-y-1">
						<Label for="em">Email</Label>
						<Input id="em" type="email" bind:value={formEmail} required />
					</div>
					<div class="space-y-1">
						<Label for="lg">Username / Login</Label>
						<Input id="lg" bind:value={formLogin} placeholder="Opsional (default email)" />
					</div>
					<div class="space-y-1">
						<Label for="pw">Password</Label>
						<Input id="pw" type="password" bind:value={formPassword} required />
					</div>
					<div class="space-y-1">
						<Label for="rl">Role</Label>
						<select
							id="rl"
							bind:value={formRoleName}
							class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
						>
							<option value="Agent">Agent</option>
							<option value="Customer">Customer</option>
							<option value="Admin">Admin</option>
						</select>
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

{#if editingUser}
	<div
		transition:fade={{ duration: 180 }}
		class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-[2px]"
	>
		<div transition:scale={{ start: 0.95, duration: 200, easing: cubicOut }} class="w-full max-w-md">
			<Card.Root class="w-full shadow-xl">
			<Card.Header class="flex flex-row items-center justify-between">
				<Card.Title>Edit User: {editingUser.login}</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (editingUser = null)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleSaveEdit} class="space-y-3">
					<div class="grid grid-cols-2 gap-3">
						<div class="space-y-1">
							<Label for="efn">Nama Depan</Label>
							<Input id="efn" bind:value={editFirstname} required disabled={savingEdit} />
						</div>
						<div class="space-y-1">
							<Label for="eln">Nama Belakang</Label>
							<Input id="eln" bind:value={editLastname} disabled={savingEdit} />
						</div>
					</div>
					<div class="space-y-1">
						<Label for="eem">Email</Label>
						<Input id="eem" type="email" bind:value={editEmail} required disabled={savingEdit} />
					</div>
					<div class="space-y-1">
						<Label for="elg">Username / Login</Label>
						<Input id="elg" bind:value={editLogin} required disabled={savingEdit} />
					</div>
					<div class="space-y-1">
						<Label for="epw">Password Baru (opsional)</Label>
						<Input
							id="epw"
							type="password"
							bind:value={editPassword}
							placeholder="Kosongkan jika tidak diubah"
							disabled={savingEdit}
						/>
					</div>
					<div class="space-y-1.5">
						<Label>Roles</Label>
						<div class="flex flex-wrap gap-3 rounded-md border p-2.5">
							{#each roles.filter((r) => r.active !== false) as r (r.id)}
								<label class="flex cursor-pointer items-center gap-1.5 text-sm">
									<input
										type="checkbox"
										checked={editRoleIds.includes(r.id)}
										onchange={() => toggleEditRole(r.id)}
										disabled={savingEdit}
										class="size-4 rounded border-input accent-primary"
									/>
									<span>{r.name}</span>
								</label>
							{/each}
						</div>
					</div>
					<div class="space-y-1.5">
						<Label>Status Akun</Label>
						<div>
							<button
								type="button"
								disabled={savingEdit}
								onclick={() => (editActive = !editActive)}
								class="inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold text-white shadow-xs transition-all duration-150 active:scale-95 {editActive
									? 'bg-emerald-600 hover:bg-emerald-700'
									: 'bg-red-600 hover:bg-red-700'}"
							>
								<span class="size-2 rounded-full bg-white/90"></span>
								{editActive ? 'Aktif (Klik untuk Nonaktifkan)' : 'Nonaktif (Klik untuk Aktifkan)'}
							</button>
						</div>
					</div>
					<div class="flex justify-end gap-2 pt-2">
						<Button type="button" variant="outline" onclick={() => (editingUser = null)} disabled={savingEdit}>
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

{#if deletingUser}
	<div
		transition:fade={{ duration: 180 }}
		class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-[2px]"
	>
		<div transition:scale={{ start: 0.95, duration: 200, easing: cubicOut }} class="w-full max-w-sm">
			<Card.Root class="w-full shadow-xl">
				<Card.Header>
					<Card.Title class="text-base text-destructive">{i18n.locale === 'id' ? 'Hapus User' : 'Delete User'}</Card.Title>
				</Card.Header>
				<Card.Content class="space-y-4">
					<p class="text-sm text-muted-foreground">
						Yakin ingin menghapus akun <span class="font-semibold text-foreground">{deletingUser.login}</span>?
						Tindakan ini tidak dapat dibatalkan.
					</p>
					<div class="flex justify-end gap-2">
						<Button type="button" variant="outline" onclick={() => (deletingUser = null)} disabled={deleting}>
							Batal
						</Button>
						<Button type="button" variant="destructive" onclick={handleDeleteUser} disabled={deleting}>
							{deleting ? 'Menghapus...' : 'Ya, Hapus'}
						</Button>
					</div>
				</Card.Content>
			</Card.Root>
		</div>
	</div>
{/if}
