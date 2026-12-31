<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { api, ApiError } from '#lib/api/client.js';
	import type { ZammadLookupItem } from '#lib/types/zammad.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import { Plus, RefreshCw, AlertCircle, Trash2, Bot, X, Pencil } from '@lucide/svelte';
	import { toast } from '#lib/stores/toast.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';

	interface TelegramChannel {
		id: number;
		active: boolean;
		group_id?: number;
		options?: {
			api_token?: string;
			mode?: 'webhook' | 'polling';
			bot?: {
				username?: string;
				first_name?: string;
				id?: number;
			};
			welcome?: string;
			goodbye?: string;
		};
	}

	interface TelegramIndexResponse {
		assets?: {
			Channel?: Record<string, TelegramChannel>;
		};
		channel_ids?: number[];
	}

	let bots = $state<TelegramChannel[]>([]);
	let groups = $state<ZammadLookupItem[]>([]);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);

	let modalMode = $state<'create' | 'edit' | null>(null);
	let editingBotId = $state<number | null>(null);
	let saving = $state(false);
	let apiToken = $state('');
	let groupId = $state('');
	let welcome = $state('Selamat datang! Silakan kirimkan pesan untuk membuat tiket layanan.');
	let goodbye = $state('Terima kasih telah menghubungi kami.');

	async function loadData() {
		loading = true;
		errorMessage = null;
		try {
			const [tgRes, grpRes] = await Promise.all([
				api.get<TelegramIndexResponse>('/api/v1/channels_telegram'),
				api.get<ZammadLookupItem[]>('/api/v1/groups')
			]);
			groups = (grpRes ?? []).filter((g) => g.active !== false);
			if (groups.length > 0 && !groupId) groupId = String(groups[0].id);

			const channelMap = tgRes.assets?.Channel ?? {};
			const ids = tgRes.channel_ids ?? [];
			bots = ids.map((id) => channelMap[String(id)]).filter(Boolean);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat bot Telegram.';
		} finally {
			loading = false;
		}
	}

	function openAddModal() {
		modalMode = 'create';
		editingBotId = null;
		apiToken = '';
		if (groups.length > 0) groupId = String(groups[0].id);
		welcome = 'Selamat datang! Silakan kirimkan pesan untuk membuat tiket layanan.';
		goodbye = 'Terima kasih telah menghubungi kami.';
	}

	function openEditModal(bot: TelegramChannel) {
		modalMode = 'edit';
		editingBotId = bot.id;
		apiToken = bot.options?.api_token ?? '';
		groupId = bot.group_id ? String(bot.group_id) : groups[0] ? String(groups[0].id) : '';
		welcome = bot.options?.welcome ?? '';
		goodbye = bot.options?.goodbye ?? '';
	}

	async function handleSaveBot(event: SubmitEvent) {
		event.preventDefault();
		if (modalMode === 'create' && !apiToken.trim()) return;

		saving = true;
		errorMessage = null;
		try {
			const payload: Record<string, unknown> = {
				group_id: groupId ? Number(groupId) : undefined,
				welcome: welcome.trim(),
				goodbye: goodbye.trim()
			};
			if (apiToken.trim()) payload.api_token = apiToken.trim();

			if (modalMode === 'create') {
				const res = await api.post<{ options?: { mode?: string } }>('/api/v1/channels_telegram', payload);
				toast.success(
					res?.options?.mode === 'polling'
						? 'Bot Telegram berhasil ditambahkan (mode Polling lokal aktif, tidak perlu domain HTTPS publik).'
						: 'Bot Telegram berhasil ditambahkan (mode Webhook HTTPS).'
				);
			} else if (modalMode === 'edit' && editingBotId !== null) {
				const res = await api.put<{ options?: { mode?: string } }>(
					`/api/v1/channels_telegram/${editingBotId}`,
					payload
				);
				toast.success(
					res?.options?.mode === 'polling'
						? 'Konfigurasi Bot Telegram diperbarui (mode Polling lokal aktif).'
						: 'Konfigurasi Bot Telegram berhasil diperbarui.'
				);
			}

			modalMode = null;
			editingBotId = null;
			apiToken = '';
			await loadData();
		} catch (err) {
			errorMessage =
				err instanceof ApiError
					? err.message
					: 'Gagal menyimpan bot Telegram. Pastikan API Token valid.';
		} finally {
			saving = false;
		}
	}

	async function toggleBot(bot: TelegramChannel) {
		errorMessage = null;
		try {
			const endpoint = bot.active
				? '/api/v1/channels_telegram_disable'
				: '/api/v1/channels_telegram_enable';
			await api.post(endpoint, { id: bot.id });
			bot.active = !bot.active;
			toast.success(`Bot ${bot.active ? 'diaktifkan' : 'dinonaktifkan'}.`);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengubah status bot.';
		}
	}

	async function deleteBot(bot: TelegramChannel) {
		errorMessage = null;
		try {
			await api.delete(`/api/v1/channels_telegram?id=${bot.id}`);
			bots = bots.filter((b) => b.id !== bot.id);
			toast.success('Bot Telegram berhasil dihapus.');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menghapus bot.';
		}
	}

	function groupName(gid?: number): string {
		return groups.find((g) => g.id === gid)?.name ?? '-';
	}

	onMount(() => {
		void loadData();
	});
</script>

<svelte:head>
	<title>Telegram Bots — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-4">
	<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-xl font-bold tracking-tight">Telegram Bots</h2>
			<p class="text-sm text-muted-foreground">
				{i18n.locale === 'id'
					? 'Hubungkan bot Telegram untuk menerima tiket masuk dan rating pelanggan.'
					: 'Connect Telegram bots to receive incoming tickets and customer ratings.'}
			</p>
		</div>
		<div class="flex shrink-0 flex-wrap items-center gap-2">
			<Button variant="outline" size="sm" class="shrink-0 whitespace-nowrap" onclick={loadData} disabled={loading}>
				<RefreshCw class="mr-2 size-3.5 {loading ? 'animate-spin' : ''}" />
				Refresh
			</Button>
			<Button size="sm" class="shrink-0 whitespace-nowrap" onclick={openAddModal}>
				<Plus class="mr-2 size-4" />
				Add Bot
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
			{#if loading}
				<div class="space-y-3 py-2">
					{#each [1, 2] as r (r)}
						<Skeleton class="h-14 w-full" />
					{/each}
				</div>
			{:else if bots.length === 0}
				<div class="animate-brisk-fade-up flex flex-col items-center gap-2 py-12 text-center">
					<Bot class="size-9 text-muted-foreground" />
					<p class="text-sm font-medium">{i18n.locale === 'id' ? 'Belum ada Bot Telegram yang dikonfigurasi' : 'No Telegram bots configured yet'}</p>
					<p class="text-xs text-muted-foreground">
						{i18n.locale === 'id' ? 'Klik tombol ' : 'Click '}<strong>Add Bot</strong>{i18n.locale === 'id' ? ' untuk memasukkan API Token dari @BotFather.' : ' to enter an API Token from @BotFather.'}
					</p>
				</div>
			{:else}
				<div class="animate-brisk-fade-up divide-y">
					{#each bots as bot (bot.id)}
						<div class="flex flex-col gap-3 py-3 @xl:flex-row @xl:items-center @xl:justify-between">
							<div class="min-w-0 flex-1 space-y-1">
								<div class="flex flex-wrap items-center gap-2">
									<span class="font-semibold">
										@{bot.options?.bot?.username ?? 'telegram_bot'}
									</span>
									<Badge variant={bot.active ? 'default' : 'outline'}>
										{bot.active ? (i18n.locale === 'id' ? 'Aktif' : 'Active') : (i18n.locale === 'id' ? 'Nonaktif' : 'Inactive')}
									</Badge>
									{#if bot.options?.mode === 'polling'}
										<Badge variant="secondary" class="text-[11px]">
											{i18n.locale === 'id' ? 'Polling (Lokal)' : 'Polling (Local)'}
										</Badge>
									{:else if bot.options?.mode === 'webhook'}
										<Badge variant="outline" class="text-[11px]">
											Webhook (HTTPS)
										</Badge>
									{/if}
								</div>
								<p class="text-xs text-muted-foreground">
									{i18n.locale === 'id' ? 'Group tujuan:' : 'Target group:'} <strong>{groupName(bot.group_id)}</strong>
								</p>
								{#if bot.options?.welcome}
									<p class="text-xs text-muted-foreground">Welcome: {bot.options.welcome}</p>
								{/if}
							</div>
							<div class="flex shrink-0 flex-wrap items-center gap-2">
								<Button variant="outline" size="sm" onclick={() => openEditModal(bot)}>
									<Pencil class="mr-1.5 size-3.5" />
									Edit
								</Button>
								<Button variant="outline" size="sm" onclick={() => toggleBot(bot)}>
									{bot.active ? (i18n.locale === 'id' ? 'Nonaktifkan' : 'Deactivate') : (i18n.locale === 'id' ? 'Aktifkan' : 'Activate')}
								</Button>
								<Button
									variant="destructive"
									size="icon"
									onclick={() => deleteBot(bot)}
									aria-label={i18n.locale === 'id' ? 'Hapus bot' : 'Delete bot'}
								>
									<Trash2 class="size-4" />
								</Button>
							</div>
						</div>
					{/each}
				</div>
			{/if}
		</Card.Content>
	</Card.Root>
</div>

{#if modalMode}
	<div class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
		<Card.Root class="w-full max-w-md">
			<Card.Header class="flex flex-row items-center justify-between">
				<Card.Title>{modalMode === 'create' ? 'Tambah Bot Telegram' : 'Edit Bot Telegram'}</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (modalMode = null)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleSaveBot} class="space-y-3">
					<div class="space-y-1">
						<Label for="tg-token">
							API Token (dari @BotFather) {modalMode === 'edit' ? '(opsional)' : ''}
						</Label>
						<Input
							id="tg-token"
							bind:value={apiToken}
							placeholder="123456789:ABCdefGHIjklMNO..."
							required={modalMode === 'create'}
							disabled={saving}
						/>
					</div>
					<div class="space-y-1">
						<Label for="tg-group">Group Tujuan</Label>
						<select
							id="tg-group"
							bind:value={groupId}
							disabled={saving}
							class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
						>
							{#each groups as g (g.id)}
								<option value={String(g.id)}>{g.name}</option>
							{/each}
						</select>
					</div>
					<div class="space-y-1">
						<Label for="tg-welcome">Pesan Sambutan (Welcome)</Label>
						<Input id="tg-welcome" bind:value={welcome} disabled={saving} />
					</div>
					<div class="space-y-1">
						<Label for="tg-goodbye">Pesan Penutup (Goodbye)</Label>
						<Input id="tg-goodbye" bind:value={goodbye} disabled={saving} />
					</div>
					<div class="flex justify-end gap-2 pt-2">
						<Button type="button" variant="outline" onclick={() => (modalMode = null)}>
							Batal
						</Button>
						<Button type="submit" disabled={saving}>
							{saving ? 'Menyimpan...' : 'Simpan Bot'}
						</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>
	</div>
{/if}
