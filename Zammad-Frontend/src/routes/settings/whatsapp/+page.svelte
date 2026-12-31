<script lang="ts">
	import { branding } from '#lib/stores/branding.svelte.js';
	import { onMount } from 'svelte';
	import { toast } from '#lib/stores/toast.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { api, ApiError } from '#lib/api/client.js';
	import type { ZammadLookupItem } from '#lib/types/zammad.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import {
		Plus,
		RefreshCw,
		AlertCircle,
		Trash2,
		MessageCircle,
		X,
		Pencil,
		Copy,
		Phone
	} from '@lucide/svelte';

	interface WhatsappChannel {
		id: number;
		active: boolean;
		group_id?: number;
		callback_url?: string;
		options?: {
			name?: string;
			business_id?: string;
			access_token?: string;
			app_secret?: string;
			phone_number_id?: string;
			phone_number?: string;
			callback_url_uuid?: string;
			verify_token?: string;
			welcome?: string;
			reminder_active?: boolean;
			reminder_message?: string;
		};
	}

	interface WhatsappIndexResponse {
		assets?: {
			Channel?: Record<string, WhatsappChannel>;
		};
		channel_ids?: number[];
	}

	interface PreloadPhoneOption {
		label: string;
		value: string;
	}

	interface PreloadResponse {
		data?: {
			phone_numbers?: PreloadPhoneOption[];
		};
	}

	let channels = $state<WhatsappChannel[]>([]);
	let groups = $state<ZammadLookupItem[]>([]);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);

	// Modal state
	let modalMode = $state<'create' | 'edit' | null>(null);
	let editingId = $state<number | null>(null);
	let saving = $state(false);
	let preloading = $state(false);
	let preloadError = $state<string | null>(null);
	let phoneOptions = $state<PreloadPhoneOption[]>([]);

	// Form fields matching Service::Channel::Whatsapp::Create / Update
	let businessId = $state('');
	let accessToken = $state('');
	let appSecret = $state('');
	let phoneNumberId = $state('');
	let groupId = $state('');
	let welcome = $state('Halo! Terima kasih telah menghubungi layanan Helpdesk kami.');
	let reminderActive = $state(false);
	let reminderMessage = $state(
		'Jendela percakapan WhatsApp 24 jam telah berakhir. Silakan kirim pesan baru jika masih membutuhkan bantuan.'
	);

	async function loadData() {
		loading = true;
		errorMessage = null;
		try {
			const [waRes, grpRes] = await Promise.all([
				api.get<WhatsappIndexResponse>('/api/v1/channels/admin/whatsapp'),
				api.get<ZammadLookupItem[]>('/api/v1/groups')
			]);
			groups = (grpRes ?? []).filter((g) => g.active !== false);
			if (groups.length > 0 && !groupId) groupId = String(groups[0].id);

			const channelMap = waRes?.assets?.Channel ?? {};
			const ids = waRes?.channel_ids ?? [];
			channels = ids.map((id) => channelMap[String(id)]).filter(Boolean);
		} catch (err) {
			errorMessage =
				err instanceof ApiError ? err.message : 'Gagal memuat daftar akun WhatsApp Business.';
		} finally {
			loading = false;
		}
	}

	function openAddModal() {
		modalMode = 'create';
		editingId = null;
		businessId = '';
		accessToken = '';
		appSecret = '';
		phoneNumberId = '';
		phoneOptions = [];
		preloadError = null;
		if (groups.length > 0) groupId = String(groups[0].id);
		welcome = 'Halo! Terima kasih telah menghubungi layanan Helpdesk kami.';
		reminderActive = false;
		reminderMessage =
			'Jendela percakapan WhatsApp 24 jam telah berakhir. Silakan kirim pesan baru jika masih membutuhkan bantuan.';
	}

	function openEditModal(ch: WhatsappChannel) {
		modalMode = 'edit';
		editingId = ch.id;
		businessId = ch.options?.business_id ?? '';
		accessToken = ch.options?.access_token ?? '';
		appSecret = ch.options?.app_secret ?? '';
		phoneNumberId = ch.options?.phone_number_id ?? '';
		phoneOptions = ch.options?.phone_number_id
			? [
					{
						value: ch.options.phone_number_id,
						label: ch.options.phone_number
							? `${ch.options.phone_number}${ch.options.name ? ` (${ch.options.name})` : ''}`
							: ch.options.phone_number_id
					}
				]
			: [];
		preloadError = null;
		groupId = ch.group_id ? String(ch.group_id) : groups[0] ? String(groups[0].id) : '';
		welcome = ch.options?.welcome ?? '';
		reminderActive = Boolean(ch.options?.reminder_active);
		reminderMessage = ch.options?.reminder_message ?? '';
	}

	async function fetchPhoneNumbers() {
		if (!businessId.trim() || !accessToken.trim()) {
			preloadError = 'Masukkan Business ID dan Access Token terlebih dahulu.';
			return;
		}
		preloading = true;
		preloadError = null;
		try {
			const payload: Record<string, unknown> = {
				business_id: businessId.trim(),
				access_token: accessToken.trim()
			};
			if (modalMode === 'edit' && editingId !== null) {
				payload.channel_id = editingId;
			}
			const res = await api.post<PreloadResponse>(
				'/api/v1/channels/admin/whatsapp/preload',
				payload
			);
			const list = res?.data?.phone_numbers ?? [];
			phoneOptions = list;
			if (list.length > 0 && !phoneNumberId) {
				phoneNumberId = String(list[0].value);
			}
			if (list.length === 0) {
				preloadError = 'Tidak ada nomor WhatsApp ditemukan pada akun Meta Business ini.';
			}
		} catch (err) {
			preloadError =
				err instanceof ApiError
					? err.message
					: 'Gagal mengambil daftar nomor dari Meta Cloud API. Periksa Business ID & Access Token.';
		} finally {
			preloading = false;
		}
	}

	async function handleSave(event: SubmitEvent) {
		event.preventDefault();
		if (!businessId.trim() || !phoneNumberId.trim()) return;

		saving = true;
		errorMessage = null;
		try {
			const payload: Record<string, unknown> = {
				group_id: groupId ? Number(groupId) : undefined,
				business_id: businessId.trim(),
				access_token: accessToken.trim(),
				app_secret: appSecret.trim(),
				phone_number_id: phoneNumberId.trim(),
				welcome: welcome.trim(),
				reminder_active: reminderActive,
				reminder_message: reminderMessage.trim()
			};

			if (modalMode === 'create') {
				await api.post('/api/v1/channels/admin/whatsapp', payload);
				toast.success('Akun WhatsApp Business berhasil dihubungkan.');
			} else if (modalMode === 'edit' && editingId !== null) {
				await api.put(`/api/v1/channels/admin/whatsapp/${editingId}`, payload);
				toast.success('Konfigurasi WhatsApp Business berhasil diperbarui.');
			}

			modalMode = null;
			editingId = null;
			await loadData();
		} catch (err) {
			errorMessage =
				err instanceof ApiError
					? err.message
					: 'Gagal menyimpan akun WhatsApp Business. Pastikan kredensial Meta Cloud API valid.';
		} finally {
			saving = false;
		}
	}

	async function toggleChannel(ch: WhatsappChannel) {
		errorMessage = null;
		try {
			const action = ch.active ? 'disable' : 'enable';
			await api.post(`/api/v1/channels/admin/whatsapp/${ch.id}/${action}`);
			ch.active = !ch.active;
			toast.success(`Akun WhatsApp ${ch.active ? 'diaktifkan' : 'dinonaktifkan'}.`);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengubah status akun.';
		}
	}

	async function deleteChannel(ch: WhatsappChannel) {
		errorMessage = null;
		try {
			await api.delete(`/api/v1/channels/admin/whatsapp/${ch.id}`);
			channels = channels.filter((c) => c.id !== ch.id);
			toast.success('Akun WhatsApp Business berhasil dihapus.');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menghapus akun WhatsApp.';
		}
	}

	function getWebhookUrl(ch: WhatsappChannel): string {
		if (ch.callback_url) return ch.callback_url;
		const uuid = ch.options?.callback_url_uuid;
		if (!uuid) return '-';
		const origin = typeof window !== 'undefined' ? window.location.origin : '';
		return `${origin}/api/v1/channels_whatsapp_webhook/${uuid}`;
	}

	async function copyText(label: string, value?: string) {
		if (!value || value === '-') return;
		try {
			await navigator.clipboard.writeText(value);
			toast.success(`${label} berhasil disalin ke clipboard.`);
		} catch {
			// Ignore clipboard permission errors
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
	<title>WhatsApp Accounts — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-4">
	<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-xl font-bold tracking-tight">WhatsApp Accounts</h2>
			<p class="text-sm text-muted-foreground">
				{i18n.locale === 'id'
					? 'Hubungkan akun WhatsApp Business (Meta Cloud API) untuk menerima dan membalas pesan tiket.'
					: 'Connect WhatsApp Business (Meta Cloud API) accounts to receive and reply to tickets.'}
			</p>
		</div>
		<div class="flex shrink-0 flex-wrap items-center gap-2">
			<Button variant="outline" size="sm" class="shrink-0 whitespace-nowrap" onclick={loadData} disabled={loading}>
				<RefreshCw class="mr-2 size-3.5 {loading ? 'animate-spin' : ''}" />
				Refresh
			</Button>
			<Button size="sm" class="shrink-0 whitespace-nowrap" onclick={openAddModal}>
				<Plus class="mr-2 size-4" />
				Add Account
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
						<Skeleton class="h-16 w-full" />
					{/each}
				</div>
			{:else if channels.length === 0}
				<div class="animate-brisk-fade-up flex flex-col items-center gap-2 py-12 text-center">
					<MessageCircle class="size-9 text-muted-foreground" />
					<p class="text-sm font-medium">{i18n.locale === 'id' ? 'Belum ada akun WhatsApp Business yang terhubung' : 'No WhatsApp Business accounts connected yet'}</p>
					<p class="max-w-md text-xs text-muted-foreground">
						{i18n.locale === 'id'
							? 'Klik tombol Add Account untuk menghubungkan WhatsApp Business Cloud API menggunakan Business ID, Access Token, dan App Secret dari Meta for Developers.'
							: 'Click Add Account to connect WhatsApp Business Cloud API using your Business ID, Access Token, and App Secret from Meta for Developers.'}
					</p>
				</div>
			{:else}
				<div class="animate-brisk-fade-up divide-y">
					{#each channels as ch (ch.id)}
						{@const webhookUrl = getWebhookUrl(ch)}
						<div class="space-y-3 py-4">
							<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
								<div class="min-w-0 flex-1 space-y-1">
									<div class="flex flex-wrap items-center gap-2">
										<span class="font-semibold">
											{ch.options?.name ?? 'WhatsApp Business'}
										</span>
										{#if ch.options?.phone_number}
											<span class="inline-flex items-center gap-1 text-xs text-muted-foreground">
												<Phone class="size-3" />
												{ch.options.phone_number}
											</span>
										{/if}
										<Badge variant={ch.active ? 'default' : 'outline'}>
											{ch.active ? (i18n.locale === 'id' ? 'Aktif' : 'Active') : (i18n.locale === 'id' ? 'Nonaktif' : 'Inactive')}
										</Badge>
									</div>
									<p class="text-xs break-all text-muted-foreground">
										Group tujuan: <strong>{groupName(ch.group_id)}</strong> • Business ID:
										<span class="font-mono">{ch.options?.business_id ?? '-'}</span>
									</p>
								</div>

								<div class="flex shrink-0 flex-wrap items-center gap-2">
									<Button variant="outline" size="sm" onclick={() => openEditModal(ch)}>
										<Pencil class="mr-1.5 size-3.5" />
										Edit
									</Button>
									<Button variant="outline" size="sm" onclick={() => toggleChannel(ch)}>
										{ch.active ? (i18n.locale === 'id' ? 'Nonaktifkan' : 'Deactivate') : (i18n.locale === 'id' ? 'Aktifkan' : 'Activate')}
									</Button>
									<Button
										variant="destructive"
										size="icon"
										onclick={() => deleteChannel(ch)}
										aria-label={i18n.locale === 'id' ? 'Hapus akun WhatsApp' : 'Delete WhatsApp account'}
									>
										<Trash2 class="size-4" />
									</Button>
								</div>
							</div>

							<!-- Meta Webhook Credentials Box -->
							<div class="grid gap-2 rounded-lg border bg-muted/40 p-3 text-xs @xl:grid-cols-2">
								<div class="min-w-0 space-y-1">
									<div class="font-medium text-muted-foreground">Callback URL (Meta Webhook)</div>
									<div class="flex min-w-0 items-center gap-1.5">
										<code class="min-w-0 flex-1 truncate rounded bg-background px-2 py-1 font-mono">
											{webhookUrl}
										</code>
										<Button
											variant="ghost"
											size="icon"
											class="size-7 shrink-0"
											onclick={() => copyText('Callback URL', webhookUrl)}
											title="Salin Callback URL"
										>
											<Copy class="size-3.5" />
										</Button>
									</div>
								</div>
								<div class="min-w-0 space-y-1">
									<div class="font-medium text-muted-foreground">Verify Token</div>
									<div class="flex min-w-0 items-center gap-1.5">
										<code class="min-w-0 flex-1 truncate rounded bg-background px-2 py-1 font-mono">
											{ch.options?.verify_token ?? '-'}
										</code>
										<Button
											variant="ghost"
											size="icon"
											class="size-7 shrink-0"
											onclick={() => copyText('Verify Token', ch.options?.verify_token)}
											title="Salin Verify Token"
										>
											<Copy class="size-3.5" />
										</Button>
									</div>
								</div>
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
		<Card.Root class="max-h-[90vh] w-full max-w-lg overflow-y-auto">
			<Card.Header class="flex flex-row items-center justify-between">
				<Card.Title>
					{modalMode === 'create' ? 'Add WhatsApp Business Account' : 'Edit WhatsApp Business Account'}
				</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (modalMode = null)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleSave} class="space-y-3.5">
					<div class="space-y-1">
						<Label for="wa-biz">WhatsApp Business Account ID</Label>
						<Input
							id="wa-biz"
							bind:value={businessId}
							placeholder="Contoh: 102938475610293"
							required
							disabled={saving}
						/>
					</div>

					<div class="space-y-1">
						<Label for="wa-token">Access Token (System User Permanent Token)</Label>
						<Input
							id="wa-token"
							type="password"
							bind:value={accessToken}
							placeholder="EAAG..."
							required={modalMode === 'create'}
							disabled={saving}
						/>
					</div>

					<div class="space-y-1">
						<Label for="wa-secret">App Secret (Meta App Dashboard)</Label>
						<Input
							id="wa-secret"
							type="password"
							bind:value={appSecret}
							placeholder="Masukkan App Secret..."
							required={modalMode === 'create'}
							disabled={saving}
						/>
					</div>

					<div class="space-y-1.5 rounded-lg border bg-muted/30 p-3">
						<div class="flex items-center justify-between gap-2">
							<Label for="wa-phone">Phone Number / Phone Number ID</Label>
							<Button
								type="button"
								variant="outline"
								size="sm"
								onclick={fetchPhoneNumbers}
								disabled={preloading || saving}
							>
								<RefreshCw class="mr-1.5 size-3.5 {preloading ? 'animate-spin' : ''}" />
								{preloading ? 'Mengambil...' : 'Ambil Nomor dari Meta'}
							</Button>
						</div>

						{#if preloadError}
							<p class="text-xs text-destructive">{preloadError}</p>
						{/if}

						{#if phoneOptions.length > 0}
							<select
								id="wa-phone"
								bind:value={phoneNumberId}
								disabled={saving}
								class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
							>
								{#each phoneOptions as opt (opt.value)}
									<option value={opt.value}>{opt.label}</option>
								{/each}
							</select>
						{:else}
							<Input
								id="wa-phone"
								bind:value={phoneNumberId}
								placeholder="Klik 'Ambil Nomor dari Meta' atau isi Phone Number ID..."
								required
								disabled={saving}
							/>
						{/if}
					</div>

					<div class="space-y-1">
						<Label for="wa-group">Group Tujuan Tiket</Label>
						<select
							id="wa-group"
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
						<Label for="wa-welcome">Pesan Sambutan Otomatis (Opsional)</Label>
						<Input id="wa-welcome" bind:value={welcome} disabled={saving} />
					</div>

					<div class="space-y-2 rounded-lg border p-3">
						<label class="flex cursor-pointer items-center gap-2 text-sm font-medium">
							<input
								type="checkbox"
								bind:checked={reminderActive}
								disabled={saving}
								class="size-4 accent-primary"
							/>
							<span>Kirim pengingat saat jendela balasan 24 jam berakhir</span>
						</label>
						{#if reminderActive}
							<div class="space-y-1 pt-1">
								<Label for="wa-reminder">Isi Pesan Pengingat</Label>
								<textarea
									id="wa-reminder"
									bind:value={reminderMessage}
									rows="2"
									disabled={saving}
									class="flex w-full rounded-md border border-input bg-background px-3 py-2 text-sm"
								></textarea>
							</div>
						{/if}
					</div>

					<div class="flex justify-end gap-2 pt-2">
						<Button type="button" variant="outline" onclick={() => (modalMode = null)} disabled={saving}>
							Batal
						</Button>
						<Button type="submit" disabled={saving}>
							{saving ? 'Menyimpan...' : 'Simpan Akun'}
						</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>
	</div>
{/if}
