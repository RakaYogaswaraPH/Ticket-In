<script lang="ts">
	import { onMount } from 'svelte';
	import { fade } from 'svelte/transition';
	import { api, ApiError } from '#lib/api/client.js';
	import { branding } from '#lib/stores/branding.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { toast } from '#lib/stores/toast.svelte.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import Skeleton from '#lib/components/ui/skeleton/Skeleton.svelte';
	import {
		Bot,
		Sparkles,
		Save,
		Zap,
		Eye,
		EyeOff,
		Trash2,
		CheckCircle2,
		AlertCircle,
		Info
	} from '@lucide/svelte';

	interface AdminAiConfigResponse {
		enabled: boolean;
		provider: string;
		base_url: string;
		model: string;
		bot_name: string;
		greeting: string;
		system_prompt: string;
		temperature: number;
		allow_customers: boolean;
		enable_actions?: boolean;
		has_api_key: boolean;
		api_key_masked: string;
	}

	const PROVIDER_PRESETS = [
		{
			id: 'google_ai_studio',
			label: 'Google AI Studio (Gemini)',
			desc: 'Gratis / kuota developer dari aistudio.google.com',
			base_url: 'https://generativelanguage.googleapis.com/v1beta/openai',
			model: 'gemini-3.5-flash-lite'
		},
		{
			id: '9router',
			label: '9router (Lokal / Self-hosted)',
			desc: 'Gateway multi-model lokal via OpenAI-compatible API',
			base_url: 'http://host.docker.internal:20128/v1',
			model: 'kr/claude-sonnet-4.5'
		},
		{
			id: 'openai',
			label: 'OpenAI',
			desc: 'Endpoint resmi API OpenAI',
			base_url: 'https://api.openai.com/v1',
			model: 'gpt-4o-mini'
		},
		{
			id: 'custom',
			label: 'Custom OpenAI-Compatible',
			desc: 'OpenRouter, Groq, Ollama, vLLM, dll.',
			base_url: '',
			model: ''
		}
	] as const;

	let loading = $state(true);
	let saving = $state(false);
	let testing = $state(false);

	let enabled = $state(false);
	let provider = $state('google_ai_studio');
	let baseUrl = $state('https://generativelanguage.googleapis.com/v1beta/openai');
	let model = $state('gemini-3.5-flash-lite');
	let apiKeyInput = $state('');
	let hasApiKey = $state(false);
	let apiKeyMasked = $state('');
	let showKey = $state(false);
	let clearApiKey = $state(false);

	let botName = $state('Asisten AI');
	let greeting = $state('Halo! Ada yang bisa saya bantu seputar tiket atau aplikasi ini?');
	let systemPrompt = $state('');
	let temperature = $state(0.4);
	let allowCustomers = $state(true);
	let enableActions = $state(true);

	let errorMessage = $state<string | null>(null);
	let savedSnapshot = $state<string>('');
	let testResult = $state<{ ok: boolean; latency?: number; reply?: string; error?: string } | null>(
		null
	);

	const currentSnapshot = $derived(
		JSON.stringify({
			enabled,
			enableActions,
			allowCustomers,
			provider,
			baseUrl: baseUrl.trim(),
			model: model.trim(),
			apiKey: clearApiKey ? '__clear__' : apiKeyInput.trim(),
			botName: botName.trim(),
			greeting: greeting.trim(),
			systemPrompt: systemPrompt.trim(),
			temperature: Number(temperature.toFixed(1))
		})
	);

	const isDirty = $derived(Boolean(savedSnapshot) && currentSnapshot !== savedSnapshot);

	function applyPreset(id: string) {
		provider = id;
		const preset = PROVIDER_PRESETS.find((p) => p.id === id);
		if (preset && preset.id !== 'custom') {
			baseUrl = preset.base_url;
			model = preset.model;
		}
		testResult = null;
	}

	async function loadConfig() {
		loading = true;
		errorMessage = null;
		try {
			const res = await api.get<AdminAiConfigResponse>('/api/v1/ai_chat/admin/config');
			enabled = res.enabled;
			provider = res.provider || 'google_ai_studio';
			baseUrl = res.base_url || '';
			model = res.model || '';
			botName = res.bot_name || 'Asisten AI';
			greeting = res.greeting || '';
			systemPrompt = res.system_prompt || '';
			temperature = Number(res.temperature ?? 0.4);
			allowCustomers = res.allow_customers !== false;
			enableActions = res.enable_actions !== false;
			apiKeyInput = '';
			hasApiKey = res.has_api_key;
			apiKeyMasked = res.api_key_masked || '';
			clearApiKey = false;
			savedSnapshot = JSON.stringify({
				enabled,
				enableActions,
				allowCustomers,
				provider,
				baseUrl: baseUrl.trim(),
				model: model.trim(),
				apiKey: '',
				botName: botName.trim(),
				greeting: greeting.trim(),
				systemPrompt: systemPrompt.trim(),
				temperature: Number(temperature.toFixed(1))
			});
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat konfigurasi AI.';
		} finally {
			loading = false;
		}
	}

	async function handleSave(event: SubmitEvent) {
		event.preventDefault();
		if (!isDirty || saving) return;
		saving = true;
		errorMessage = null;
		try {
			const configPayload: Record<string, unknown> = {
				enabled,
				provider,
				base_url: baseUrl.trim(),
				model: model.trim(),
				clear_api_key: clearApiKey,
				bot_name: botName.trim(),
				greeting: greeting.trim(),
				system_prompt: systemPrompt.trim(),
				temperature,
				allow_customers: allowCustomers,
				enable_actions: enableActions
			};
			if (apiKeyInput.trim()) {
				configPayload.api_key = apiKeyInput.trim();
			}

			const res = await api.put<{
				message: string;
				has_api_key: boolean;
				api_key_masked: string;
			}>('/api/v1/ai_chat/admin/config', {
				config: configPayload
			});
			apiKeyInput = '';
			hasApiKey = res.has_api_key;
			apiKeyMasked = res.api_key_masked || '';
			clearApiKey = false;
			savedSnapshot = JSON.stringify({
				enabled,
				enableActions,
				allowCustomers,
				provider,
				baseUrl: baseUrl.trim(),
				model: model.trim(),
				apiKey: '',
				botName: botName.trim(),
				greeting: greeting.trim(),
				systemPrompt: systemPrompt.trim(),
				temperature: Number(temperature.toFixed(1))
			});
			toast.success(res.message || 'Konfigurasi Asisten AI berhasil disimpan.');
			if (typeof window !== 'undefined') {
				window.dispatchEvent(new CustomEvent('brisk:ai-config-updated'));
			}
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan konfigurasi AI.';
		} finally {
			saving = false;
		}
	}

	async function handleTestConnection() {
		testing = true;
		testResult = null;
		errorMessage = null;
		try {
			const testConfig: Record<string, unknown> = {
				base_url: baseUrl.trim(),
				model: model.trim()
			};
			if (apiKeyInput.trim()) {
				testConfig.api_key = apiKeyInput.trim();
			}
			const res = await api.post<{ latency_ms: number; reply: string }>(
				'/api/v1/ai_chat/admin/test',
				{
					config: testConfig
				}
			);
			testResult = {
				ok: true,
				latency: res.latency_ms,
				reply: res.reply
			};
		} catch (err) {
			testResult = {
				ok: false,
				error: err instanceof ApiError ? err.message : 'Tes koneksi gagal.'
			};
		} finally {
			testing = false;
		}
	}

	onMount(() => {
		void loadConfig();
	});
</script>

<svelte:head>
	<title>{branding.pageTitle('AI Assistant')}</title>
</svelte:head>

<div class="space-y-5 pb-8">
	<div class="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
		<div class="min-w-0 flex-1">
			<div class="flex flex-wrap items-center gap-2">
				<h2 class="text-2xl font-bold tracking-tight">AI Assistant (Chatbot)</h2>
				<Badge variant={enabled ? 'default' : 'outline'}>
					{enabled ? i18n.t('common.active') : i18n.t('common.inactive')}
				</Badge>
			</div>
			<p class="text-sm text-muted-foreground">
				{i18n.locale === 'id'
					? 'Atur chatbot mengambang berbasis OpenAI-compatible API (Google AI Studio, 9router, OpenAI, dll).'
					: 'Configure the floating chatbot powered by any OpenAI-compatible API (Google AI Studio, 9router, OpenAI, etc.).'}
			</p>
		</div>
	</div>

	{#if errorMessage}
		<div
			transition:fade={{ duration: 150 }}
			role="alert"
			class="flex items-center gap-2 rounded-xl border border-destructive/30 bg-destructive/10 px-4 py-3 text-sm text-destructive"
		>
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	{#if loading}
		<Card.Root>
			<Card.Content class="space-y-4 pt-6">
				<Skeleton class="h-10 w-full" />
				<Skeleton class="h-24 w-full" />
				<Skeleton class="h-10 w-full" />
			</Card.Content>
		</Card.Root>
	{:else}
		<form onsubmit={handleSave} class="space-y-5">
			<!-- Status & Akses -->
			<Card.Root>
				<Card.Header class="pb-3">
					<Card.Title class="flex items-center gap-2 text-base">
						<Bot class="size-4 text-primary" />
						<span>{i18n.locale === 'id' ? 'Status & Hak Akses Widget' : 'Widget Status & Permissions'}</span>
					</Card.Title>
				</Card.Header>
				<Card.Content class="grid gap-3 @lg:grid-cols-3">
					<label
						class="flex cursor-pointer items-start gap-3 rounded-xl border bg-muted/25 p-3.5 select-none"
					>
						<input
							type="checkbox"
							bind:checked={enabled}
							class="mt-0.5 size-4 rounded border-input accent-primary"
						/>
						<span class="text-xs">
							<span class="block font-semibold text-foreground">{i18n.locale === 'id' ? 'Aktifkan Widget Chatbot' : 'Enable Chatbot Widget'}</span>
							<span class="text-muted-foreground">
								{i18n.locale === 'id'
									? 'Tampilkan ikon chat mengambang (bisa digeser) di seluruh halaman portal.'
									: 'Show the draggable floating chat bubble across all portal pages.'}
							</span>
						</span>
					</label>

					<label
						class="flex cursor-pointer items-start gap-3 rounded-xl border bg-muted/25 p-3.5 select-none"
					>
						<input
							type="checkbox"
							bind:checked={enableActions}
							class="mt-0.5 size-4 rounded border-input accent-primary"
						/>
						<span class="text-xs">
							<span class="block font-semibold text-foreground">{i18n.locale === 'id' ? 'Mode Tindakan Agent (Co-Pilot)' : 'Agent Action Mode (Co-Pilot)'}</span>
							<span class="text-muted-foreground">
								{i18n.locale === 'id'
									? 'Izinkan AI menutup, mengubah, atau membalas tiket (wajib konfirmasi 2-langkah).'
									: 'Allow AI to close, update, or reply to tickets (2-step confirmation required).'}
							</span>
						</span>
					</label>

					<label
						class="flex cursor-pointer items-start gap-3 rounded-xl border bg-muted/25 p-3.5 select-none"
					>
						<input
							type="checkbox"
							bind:checked={allowCustomers}
							class="mt-0.5 size-4 rounded border-input accent-primary"
						/>
						<span class="text-xs">
							<span class="block font-semibold text-foreground">{i18n.locale === 'id' ? 'Izinkan Role Customer' : 'Allow Customer Role'}</span>
							<span class="text-muted-foreground">
								{i18n.locale === 'id'
									? 'Customer hanya dapat mengakses & membuat tiket miliknya sendiri.'
									: 'Customers can only view and create their own tickets.'}
							</span>
						</span>
					</label>
				</Card.Content>
			</Card.Root>

			<!-- Provider & API Endpoint -->
			<Card.Root>
				<Card.Header class="pb-3">
					<Card.Title class="flex items-center gap-2 text-base">
						<Sparkles class="size-4 text-primary" />
						<span>{i18n.locale === 'id' ? 'Provider & Koneksi Model AI' : 'AI Provider & Model Connection'}</span>
					</Card.Title>
					<Card.Description>
						{i18n.locale === 'id'
							? 'Pilih preset atau masukkan endpoint OpenAI-compatible buatan sendiri.'
							: 'Pick a preset or enter your own OpenAI-compatible endpoint.'}
					</Card.Description>
				</Card.Header>
				<Card.Content class="space-y-4">
					<div class="grid gap-2.5 @lg:grid-cols-2">
						{#each PROVIDER_PRESETS as preset (preset.id)}
							<button
								type="button"
								onclick={() => applyPreset(preset.id)}
								class="flex flex-col items-start rounded-xl border p-3 text-left transition-all {provider ===
								preset.id
									? 'border-primary bg-accent/60 ring-2 ring-primary/20'
									: 'bg-card hover:border-primary/40'}"
							>
								<span class="text-xs font-semibold text-foreground">{preset.label}</span>
								<span class="mt-0.5 text-[11px] text-muted-foreground">{preset.desc}</span>
							</button>
						{/each}
					</div>

					{#if provider === '9router'}
						<div class="flex items-start gap-2 rounded-xl border border-blue-500/25 bg-blue-500/10 p-3 text-xs text-blue-800 dark:text-blue-200">
							<Info class="mt-0.5 size-4 shrink-0 text-blue-600 dark:text-blue-400" />
							<span>
								{#if i18n.locale === 'id'}
									Karena backend berjalan di dalam Docker, gunakan <code class="rounded bg-blue-500/15 px-1 font-mono">http://host.docker.internal:20128/v1</code> (bukan <code class="rounded bg-blue-500/15 px-1 font-mono">localhost</code>) agar container dapat menjangkau 9router di komputer host.
								{:else}
									Because the backend runs inside Docker, use <code class="rounded bg-blue-500/15 px-1 font-mono">http://host.docker.internal:20128/v1</code> (not <code class="rounded bg-blue-500/15 px-1 font-mono">localhost</code>) so the container can reach 9router on the host machine.
								{/if}
							</span>
						</div>
					{/if}

					<div class="grid gap-4 @lg:grid-cols-2">
						<div class="space-y-1.5">
							<Label for="ai-base-url">Base URL (OpenAI-Compatible)</Label>
							<Input
								id="ai-base-url"
								bind:value={baseUrl}
								placeholder="https://generativelanguage.googleapis.com/v1beta/openai"
							/>
						</div>
						<div class="space-y-1.5">
							<Label for="ai-model">{i18n.locale === 'id' ? 'Nama Model' : 'Model Name'}</Label>
							<Input
								id="ai-model"
								bind:value={model}
								placeholder="gemini-3.5-flash-lite"
							/>
						</div>
					</div>

					<div class="space-y-1.5">
						<div class="flex flex-wrap items-center justify-between gap-2">
							<Label for="ai-api-key">API Key</Label>
							{#if hasApiKey && !clearApiKey}
								<div class="flex items-center gap-2 text-[11px]">
									<Badge variant="secondary" class="font-mono">{apiKeyMasked}</Badge>
									<button
										type="button"
										onclick={() => {
											clearApiKey = true;
											apiKeyInput = '';
										}}
										class="inline-flex items-center gap-1 text-destructive hover:underline"
									>
										<Trash2 class="size-3" />
										{i18n.locale === 'id' ? 'Hapus Key' : 'Remove Key'}
									</button>
								</div>
							{:else if clearApiKey}
								<button
									type="button"
									onclick={() => (clearApiKey = false)}
									class="text-[11px] text-primary hover:underline"
								>
									{i18n.locale === 'id' ? 'Batal hapus key' : 'Cancel key removal'}
								</button>
							{/if}
						</div>

						<div class="relative">
							<Input
								id="ai-api-key"
								type={showKey ? 'text' : 'password'}
								bind:value={apiKeyInput}
								oninput={() => {
									if (clearApiKey && apiKeyInput.trim()) clearApiKey = false;
								}}
								placeholder={hasApiKey && !clearApiKey
									? i18n.locale === 'id'
										? 'Biarkan kosong untuk mempertahankan API key tersimpan'
										: 'Leave blank to keep the saved API key'
									: i18n.locale === 'id'
										? 'Tempel API key di sini (opsional untuk endpoint lokal)'
										: 'Paste API key here (optional for local endpoints)'}
								class="pr-10 font-mono text-xs"
							/>
							<button
								type="button"
								onclick={() => (showKey = !showKey)}
								aria-label={showKey
									? i18n.locale === 'id'
										? 'Sembunyikan API key'
										: 'Hide API key'
									: i18n.locale === 'id'
										? 'Tampilkan API key'
										: 'Show API key'}
								class="absolute top-1/2 right-2.5 -translate-y-1/2 text-muted-foreground hover:text-foreground"
							>
								{#if showKey}
									<EyeOff class="size-4" />
								{:else}
									<Eye class="size-4" />
								{/if}
							</button>
						</div>
						<p class="text-[11px] text-muted-foreground">
							{i18n.locale === 'id'
								? 'Disimpan aman di database backend & tidak pernah dikirim ke browser pengguna.'
								: 'Stored securely in the backend database and never sent to user browsers.'}
						</p>
					</div>

					<div class="flex flex-wrap items-center gap-2.5 pt-1">
						<Button
							type="button"
							variant="outline"
							size="sm"
							onclick={handleTestConnection}
							disabled={testing || !baseUrl.trim() || !model.trim()}
						>
							<Zap class="mr-1.5 size-3.5 text-primary {testing ? 'animate-pulse' : ''}" />
							{testing
								? i18n.locale === 'id'
									? 'Menguji...'
									: 'Testing...'
								: i18n.locale === 'id'
									? 'Tes Koneksi AI'
									: 'Test AI Connection'}
						</Button>

						{#if testResult?.ok}
							<span class="inline-flex items-center gap-1.5 text-xs font-medium text-emerald-600 dark:text-emerald-400">
								<CheckCircle2 class="size-3.5" />
								{i18n.locale === 'id' ? 'Terhubung' : 'Connected'} ({testResult.latency} ms): "{testResult.reply}"
							</span>
						{:else if testResult && !testResult.ok}
							<span class="inline-flex items-center gap-1.5 text-xs font-medium text-destructive">
								<AlertCircle class="size-3.5 shrink-0" />
								{testResult.error}
							</span>
						{/if}
					</div>
				</Card.Content>
			</Card.Root>

			<!-- Identitas & Persona Bot -->
			<Card.Root>
				<Card.Header class="pb-3">
					<Card.Title class="text-base">{i18n.locale === 'id' ? 'Identitas & Persona Asisten' : 'Assistant Identity & Persona'}</Card.Title>
				</Card.Header>
				<Card.Content class="space-y-4">
					<div class="grid gap-4 @lg:grid-cols-2">
						<div class="space-y-1.5">
							<Label for="ai-bot-name">{i18n.locale === 'id' ? 'Nama Bot' : 'Bot Name'}</Label>
							<Input id="ai-bot-name" bind:value={botName} maxlength={40} placeholder={i18n.locale === 'id' ? 'Asisten AI' : 'AI Assistant'} />
						</div>
						<div class="space-y-1.5">
							<div class="flex items-center justify-between">
								<Label for="ai-temp">{i18n.locale === 'id' ? 'Kreativitas (Temperature)' : 'Creativity (Temperature)'}</Label>
								<span class="font-mono text-xs text-muted-foreground">{temperature.toFixed(1)}</span>
							</div>
							<input
								id="ai-temp"
								type="range"
								min="0"
								max="1.2"
								step="0.1"
								bind:value={temperature}
								class="h-9 w-full accent-primary"
							/>
						</div>
					</div>

					<div class="space-y-1.5">
						<Label for="ai-greeting">{i18n.locale === 'id' ? 'Pesan Sapaan Awal' : 'Initial Greeting Message'}</Label>
						<Input
							id="ai-greeting"
							bind:value={greeting}
							placeholder={i18n.locale === 'id'
								? 'Halo! Ada yang bisa saya bantu seputar tiket atau aplikasi ini?'
								: 'Hi! How can I help you with your tickets or this portal?'}
						/>
					</div>

					<div class="space-y-1.5">
						<Label for="ai-system">{i18n.locale === 'id' ? 'Instruksi Sistem (System Prompt)' : 'System Prompt'}</Label>
						<textarea
							id="ai-system"
							rows="4"
							bind:value={systemPrompt}
							class="flex w-full rounded-lg border border-input bg-background px-3 py-2 text-sm text-foreground focus-visible:border-primary focus-visible:ring-2 focus-visible:ring-primary/20 focus-visible:outline-none"
						></textarea>
					</div>
				</Card.Content>
			</Card.Root>

			<div class="flex justify-end">
				<Button type="submit" disabled={saving || !isDirty}>
					<Save class="mr-2 size-4" />
					{saving ? i18n.t('common.saving') : isDirty ? (i18n.locale === 'id' ? 'Simpan Konfigurasi AI' : 'Save AI Configuration') : i18n.t('common.saved')}
				</Button>
			</div>
		</form>
	{/if}
</div>
