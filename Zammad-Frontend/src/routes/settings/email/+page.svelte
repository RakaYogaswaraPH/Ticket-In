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
	import { Mail, RefreshCw, AlertCircle, Plus, Trash2, X, Send } from '@lucide/svelte';
	import { toast } from '#lib/stores/toast.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';

	interface EmailChannelAsset {
		id: number;
		area: string;
		active: boolean;
		group_id?: number;
		status_in?: string;
		status_out?: string;
		last_log_in?: string | null;
		last_log_out?: string | null;
		options?: {
			inbound?: {
				adapter?: string;
				options?: { host?: string; port?: number; user?: string; ssl?: string | boolean };
			};
			outbound?: {
				adapter?: string;
				options?: { host?: string; port?: number; user?: string };
			};
		};
	}

	interface EmailIndexResponse {
		assets?: {
			Channel?: Record<string, EmailChannelAsset>;
		};
		account_channel_ids?: number[];
		notification_channel_ids?: number[];
		config?: {
			notification_sender?: string;
		};
	}

	interface EmailActionResult {
		result?: string;
		message?: string;
		message_human?: string;
	}

	let accounts = $state<EmailChannelAsset[]>([]);
	let notificationChannels = $state<EmailChannelAsset[]>([]);
	let notificationSender = $state('');
	let groups = $state<ZammadLookupItem[]>([]);
	let loading = $state(true);
	let errorMessage = $state<string | null>(null);

	// Outbound Notification Modal
	let showOutboundModal = $state(false);
	let saving = $state(false);
	let adapter = $state<'smtp' | 'sendmail'>('smtp');
	let smtpHost = $state('');
	let smtpPort = $state('587');
	let smtpUser = $state('');
	let smtpPassword = $state('');

	// Full Email Account (IMAP + SMTP) Modal
	let showAccountModal = $state(false);
	let accRealname = $state('IT Helpdesk');
	let accEmail = $state('');
	let accGroupId = $state('');
	let imapHost = $state('');
	let imapPort = $state('993');
	let imapSsl = $state<'ssl' | 'starttls' | 'off'>('ssl');
	let imapUser = $state('');
	let imapPassword = $state('');
	let outHost = $state('');
	let outPort = $state('587');
	let outUser = $state('');
	let outPassword = $state('');

	async function loadData() {
		loading = true;
		errorMessage = null;
		try {
			const [emRes, grpRes] = await Promise.all([
				api.get<EmailIndexResponse>('/api/v1/channels_email'),
				api.get<ZammadLookupItem[]>('/api/v1/groups')
			]);
			groups = (grpRes ?? []).filter((g) => g.active !== false);
			if (groups.length > 0 && !accGroupId) accGroupId = String(groups[0].id);

			const channelMap = emRes?.assets?.Channel ?? {};
			const accIds = emRes?.account_channel_ids ?? [];
			const notifIds = emRes?.notification_channel_ids ?? [];

			accounts = accIds.map((id) => channelMap[String(id)]).filter(Boolean);
			notificationChannels = notifIds.map((id) => channelMap[String(id)]).filter(Boolean);
			notificationSender = emRes?.config?.notification_sender ?? '';

			const currentNotif = notificationChannels[0];
			if (currentNotif?.options?.outbound) {
				const out = currentNotif.options.outbound;
				if (out.adapter === 'sendmail' || out.adapter === 'smtp') {
					adapter = out.adapter;
				}
				smtpHost = out.options?.host ?? '';
				smtpPort = String(out.options?.port ?? 587);
				smtpUser = out.options?.user ?? '';
			}
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat konfigurasi Email.';
		} finally {
			loading = false;
		}
	}

	async function handleSaveNotification(event: SubmitEvent) {
		event.preventDefault();
		saving = true;
		errorMessage = null;
		try {
			const payload: Record<string, unknown> = {
				adapter,
				options:
					adapter === 'smtp'
						? {
								host: smtpHost.trim(),
								port: smtpPort ? Number(smtpPort) : 587,
								user: smtpUser.trim(),
								password: smtpPassword,
								enable_starttls_auto: true
							}
						: {}
			};

			const res = await api.post<EmailActionResult>('/api/v1/channels_email_notification', payload);
			if (res && res.result && res.result !== 'ok') {
				errorMessage =
					res.message_human || res.message || 'Verifikasi koneksi SMTP gagal. Periksa kredensial.';
				return;
			}

			showOutboundModal = false;
			smtpPassword = '';
			toast.success('Konfigurasi Email Notification (SMTP) berhasil diverifikasi dan disimpan.');
			await loadData();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan konfigurasi SMTP.';
		} finally {
			saving = false;
		}
	}

	async function handleSaveAccount(event: SubmitEvent) {
		event.preventDefault();
		saving = true;
		errorMessage = null;
		try {
			const res = await api.post<EmailActionResult>('/api/v1/channels_email_verify', {
				email: accEmail.trim(),
				group_id: accGroupId ? Number(accGroupId) : undefined,
				meta: {
					realname: accRealname.trim(),
					email: accEmail.trim()
				},
				inbound: {
					adapter: 'imap',
					options: {
						host: imapHost.trim(),
						port: imapPort ? Number(imapPort) : 993,
						ssl: imapSsl,
						user: imapUser.trim() || accEmail.trim(),
						password: imapPassword
					}
				},
				outbound: {
					adapter: 'smtp',
					options: {
						host: outHost.trim(),
						port: outPort ? Number(outPort) : 587,
						user: outUser.trim() || accEmail.trim(),
						password: outPassword || imapPassword,
						enable_starttls_auto: true
					}
				}
			});

			if (res && res.result && res.result !== 'ok') {
				errorMessage =
					res.message_human ||
					res.message ||
					'Verifikasi akun IMAP/SMTP gagal. Pastikan host, port, dan password benar.';
				return;
			}

			showAccountModal = false;
			imapPassword = '';
			outPassword = '';
			toast.success('Akun Email (IMAP/SMTP) berhasil diverifikasi dan dihubungkan.');
			await loadData();
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memverifikasi akun email.';
		} finally {
			saving = false;
		}
	}

	async function toggleAccount(acc: EmailChannelAsset) {
		errorMessage = null;
		try {
			const ep = acc.active ? '/api/v1/channels_email_disable' : '/api/v1/channels_email_enable';
			await api.post(ep, { id: acc.id });
			acc.active = !acc.active;
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mengubah status akun email.';
		}
	}

	async function deleteAccount(acc: EmailChannelAsset) {
		errorMessage = null;
		try {
			await api.delete(`/api/v1/channels_email?id=${acc.id}`);
			accounts = accounts.filter((a) => a.id !== acc.id);
			toast.success('Akun email dihapus.');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menghapus akun email.';
		}
	}

	onMount(() => {
		void loadData();
	});
</script>

<svelte:head>
	<title>Email Channels — {branding.config.app_name}</title>
</svelte:head>

<div class="space-y-4">
	<div class="flex flex-col gap-3 @2xl:flex-row @2xl:items-center @2xl:justify-between">
		<div class="min-w-0 flex-1">
			<h2 class="text-xl font-bold tracking-tight">Email Channels</h2>
			<p class="text-sm text-muted-foreground">
				{i18n.locale === 'id'
					? 'Kelola akun email tiket (IMAP/SMTP) dan pengiriman notifikasi sistem.'
					: 'Manage ticket email accounts (IMAP/SMTP) and system notifications.'}
			</p>
		</div>
		<div class="flex shrink-0 flex-wrap items-center gap-2">
			<Button variant="outline" size="sm" class="shrink-0 whitespace-nowrap" onclick={loadData} disabled={loading}>
				<RefreshCw class="mr-2 size-3.5 {loading ? 'animate-spin' : ''}" />
				Refresh
			</Button>
			<Button variant="outline" size="sm" class="shrink-0 whitespace-nowrap" onclick={() => (showOutboundModal = true)}>
				<Send class="mr-2 size-3.5" />
				Email Notification (SMTP)
			</Button>
			<Button size="sm" class="shrink-0 whitespace-nowrap" onclick={() => (showAccountModal = true)}>
				<Plus class="mr-2 size-4" />
				Add Email Account
			</Button>
		</div>
	</div>

	{#if errorMessage}
		<div class="flex items-center gap-2 rounded-md border border-destructive/30 bg-destructive/10 p-3 text-sm text-destructive">
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	<!-- System Notification Outbound Summary -->
	<Card.Root>
		<Card.Header class="pb-3">
			<Card.Title class="text-base">Email Notification Outbound</Card.Title>
			<Card.Description>
				{i18n.locale === 'id' ? 'Pengirim notifikasi sistem:' : 'System notification sender:'} <span class="font-mono">{notificationSender || '-'}</span>
			</Card.Description>
		</Card.Header>
		<Card.Content>
			{#if loading}
				<Skeleton class="h-10 w-full" />
			{:else if notificationChannels.length === 0}
				<p class="text-xs text-muted-foreground">
					Belum ada kanal SMTP notifikasi aktif. Klik <strong>Email Notification (SMTP)</strong> untuk mengonfigurasi.
				</p>
			{:else}
				{#each notificationChannels as nc (nc.id)}
					<div class="flex flex-wrap items-center justify-between gap-2 rounded-lg border bg-muted/30 p-3 text-sm">
						<div>
							<span class="font-medium uppercase">{nc.options?.outbound?.adapter ?? 'sendmail'}</span>
							{#if nc.options?.outbound?.options?.host}
								<span class="text-muted-foreground">
									— {nc.options.outbound.options.host}:{nc.options.outbound.options.port ?? 587}
									({nc.options.outbound.options.user ?? '-'})
								</span>
							{/if}
						</div>
						<Badge variant="default">{i18n.locale === 'id' ? 'Aktif' : 'Active'}</Badge>
					</div>
				{/each}
			{/if}
		</Card.Content>
	</Card.Root>

	<!-- Email Accounts (IMAP + SMTP) -->
	<Card.Root>
		<Card.Header class="pb-3">
			<Card.Title class="text-base">{i18n.locale === 'id' ? 'Email Accounts (Tiket Masuk & Balasan)' : 'Email Accounts (Incoming & Replies)'}</Card.Title>
		</Card.Header>
		<Card.Content>
			{#if loading}
				<div class="space-y-3 py-2">
					{#each [1, 2] as r (r)}
						<Skeleton class="h-14 w-full" />
					{/each}
				</div>
			{:else if accounts.length === 0}
				<div class="flex flex-col items-center gap-2 py-10 text-center">
					<Mail class="size-9 text-muted-foreground" />
					<p class="text-sm font-medium">{i18n.locale === 'id' ? 'Belum ada akun Email terhubung' : 'No email accounts connected yet'}</p>
					<p class="text-xs text-muted-foreground">
						Klik <strong>Add Email Account</strong> untuk menghubungkan kotak masuk IMAP &amp; pengiriman SMTP.
					</p>
				</div>
			{:else}
				<div class="animate-brisk-fade-up divide-y">
					{#each accounts as acc (acc.id)}
						<div class="flex flex-col gap-3 py-3 @xl:flex-row @xl:items-center @xl:justify-between">
							<div class="min-w-0 flex-1 space-y-1">
								<div class="flex flex-wrap items-center gap-2">
									<span class="truncate font-semibold">
										{acc.options?.inbound?.options?.user ??
											acc.options?.outbound?.options?.user ??
											`Account #${acc.id}`}
									</span>
									<Badge variant={acc.active ? 'default' : 'outline'}>
										{acc.active ? 'Aktif' : 'Nonaktif'}
									</Badge>
								</div>
								<p class="text-xs break-all text-muted-foreground">
									Inbound: {acc.options?.inbound?.adapter ?? '-'} ({acc.options?.inbound?.options?.host ?? '-'})
									• Outbound: {acc.options?.outbound?.adapter ?? '-'} ({acc.options?.outbound?.options?.host ?? '-'})
								</p>
								<p class="text-xs text-muted-foreground">
									Group: <strong>{groups.find((g) => g.id === acc.group_id)?.name ?? '-'}</strong>
								</p>
								{#if acc.last_log_in || acc.last_log_out}
									<p class="text-xs break-words text-destructive">
										{acc.last_log_in || acc.last_log_out}
									</p>
								{/if}
							</div>
							<div class="flex shrink-0 items-center gap-2">
								<Button variant="outline" size="sm" onclick={() => toggleAccount(acc)}>
									{acc.active ? 'Nonaktifkan' : 'Aktifkan'}
								</Button>
								<Button variant="destructive" size="icon" onclick={() => deleteAccount(acc)}>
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

{#if showOutboundModal}
	<div class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
		<Card.Root class="w-full max-w-md">
			<Card.Header class="flex flex-row items-center justify-between">
				<Card.Title>Email Notification (SMTP)</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (showOutboundModal = false)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleSaveNotification} class="space-y-3">
					<div class="space-y-1">
						<Label for="em-adapter">Adapter</Label>
						<select
							id="em-adapter"
							bind:value={adapter}
							class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
						>
							<option value="smtp">SMTP</option>
							<option value="sendmail">Local Sendmail</option>
						</select>
					</div>
					{#if adapter === 'smtp'}
						<div class="grid grid-cols-3 gap-2">
							<div class="col-span-2 space-y-1">
								<Label for="em-host">SMTP Host</Label>
								<Input id="em-host" bind:value={smtpHost} placeholder="smtp.gmail.com" required />
							</div>
							<div class="space-y-1">
								<Label for="em-port">Port</Label>
								<Input id="em-port" type="number" bind:value={smtpPort} required />
							</div>
						</div>
						<div class="space-y-1">
							<Label for="em-user">Username / Email</Label>
							<Input id="em-user" bind:value={smtpUser} required />
						</div>
						<div class="space-y-1">
							<Label for="em-pass">Password / App Password</Label>
							<Input id="em-pass" type="password" bind:value={smtpPassword} required />
						</div>
					{/if}
					<div class="flex justify-end gap-2 pt-2">
						<Button type="button" variant="outline" onclick={() => (showOutboundModal = false)} disabled={saving}>
							Batal
						</Button>
						<Button type="submit" disabled={saving}>
							{saving ? 'Memverifikasi...' : 'Verifikasi & Simpan'}
						</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>
	</div>
{/if}

{#if showAccountModal}
	<div class="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
		<Card.Root class="max-h-[90vh] w-full max-w-lg overflow-y-auto">
			<Card.Header class="flex flex-row items-center justify-between">
				<Card.Title>Add Email Account (IMAP + SMTP)</Card.Title>
				<Button variant="ghost" size="icon" onclick={() => (showAccountModal = false)}>
					<X class="size-4" />
				</Button>
			</Card.Header>
			<Card.Content>
				<form onsubmit={handleSaveAccount} class="space-y-3">
					<div class="grid gap-2 sm:grid-cols-2">
						<div class="space-y-1">
							<Label for="acc-name">Nama Pengirim</Label>
							<Input id="acc-name" bind:value={accRealname} required />
						</div>
						<div class="space-y-1">
							<Label for="acc-email">Alamat Email</Label>
							<Input id="acc-email" type="email" bind:value={accEmail} placeholder="helpdesk@instansi.id" required />
						</div>
					</div>

					<div class="space-y-1">
						<Label for="acc-grp">Group Tujuan</Label>
						<select
							id="acc-grp"
							bind:value={accGroupId}
							class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm"
						>
							{#each groups as g (g.id)}
								<option value={String(g.id)}>{g.name}</option>
							{/each}
						</select>
					</div>

					<div class="space-y-2 rounded-lg border bg-muted/30 p-3">
						<div class="text-xs font-semibold tracking-wide text-muted-foreground uppercase">
							Inbound (IMAP)
						</div>
						<div class="grid grid-cols-3 gap-2">
							<div class="col-span-2 space-y-1">
								<Label for="im-host">IMAP Host</Label>
								<Input id="im-host" bind:value={imapHost} placeholder="imap.gmail.com" required />
							</div>
							<div class="space-y-1">
								<Label for="im-port">Port</Label>
								<Input id="im-port" type="number" bind:value={imapPort} required />
							</div>
						</div>
						<div class="grid gap-2 sm:grid-cols-3">
							<div class="space-y-1">
								<Label for="im-ssl">Enkripsi</Label>
								<select
									id="im-ssl"
									bind:value={imapSsl}
									class="flex h-9 w-full rounded-md border border-input bg-background px-2 py-1 text-sm"
								>
									<option value="ssl">SSL/TLS</option>
									<option value="starttls">STARTTLS</option>
									<option value="off">Tanpa SSL</option>
								</select>
							</div>
							<div class="space-y-1">
								<Label for="im-user">Username IMAP</Label>
								<Input id="im-user" bind:value={imapUser} placeholder="(sama dgn email)" />
							</div>
							<div class="space-y-1">
								<Label for="im-pass">Password</Label>
								<Input id="im-pass" type="password" bind:value={imapPassword} required />
							</div>
						</div>
					</div>

					<div class="space-y-2 rounded-lg border bg-muted/30 p-3">
						<div class="text-xs font-semibold tracking-wide text-muted-foreground uppercase">
							Outbound (SMTP)
						</div>
						<div class="grid grid-cols-3 gap-2">
							<div class="col-span-2 space-y-1">
								<Label for="out-host">SMTP Host</Label>
								<Input id="out-host" bind:value={outHost} placeholder="smtp.gmail.com" required />
							</div>
							<div class="space-y-1">
								<Label for="out-port">Port</Label>
								<Input id="out-port" type="number" bind:value={outPort} required />
							</div>
						</div>
						<div class="grid gap-2 sm:grid-cols-2">
							<div class="space-y-1">
								<Label for="out-user">Username SMTP</Label>
								<Input id="out-user" bind:value={outUser} placeholder="(sama dgn email)" />
							</div>
							<div class="space-y-1">
								<Label for="out-pass">Password SMTP</Label>
								<Input id="out-pass" type="password" bind:value={outPassword} placeholder="(sama dgn IMAP)" />
							</div>
						</div>
					</div>

					<div class="flex justify-end gap-2 pt-2">
						<Button type="button" variant="outline" onclick={() => (showAccountModal = false)} disabled={saving}>
							Batal
						</Button>
						<Button type="submit" disabled={saving}>
							{saving ? 'Memverifikasi (maks 30 dtk)...' : 'Verifikasi & Tambah'}
						</Button>
					</div>
				</form>
			</Card.Content>
		</Card.Root>
	</div>
{/if}
