<script lang="ts">
	import { onMount } from 'svelte';
	import { api, ApiError } from '#lib/api/client.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { toast } from '#lib/stores/toast.svelte.js';
	import type { SopBarColor, SopConfig } from '#lib/types/zammad.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { Badge } from '#lib/components/ui/badge/index.js';
	import {
		AlertCircle,
		Clock,
		Loader2,
		Plus,
		RotateCcw,
		Save,
		Trash2
	} from '@lucide/svelte';

	type TimeUnit = 'minutes' | 'hours' | 'days';

	interface EditableCategory {
		uid: string;
		label: string;
		unbounded: boolean;
		value: number;
		unit: TimeUnit;
		color: SopBarColor;
	}

	const COLOR_OPTIONS: Array<{ key: SopBarColor; label: string; barClass: string }> = [
		{ key: 'emerald', label: 'Hijau', barClass: 'bg-emerald-500' },
		{ key: 'teal', label: 'Teal', barClass: 'bg-teal-500' },
		{ key: 'blue', label: 'Biru', barClass: 'bg-blue-500' },
		{ key: 'amber', label: 'Kuning', barClass: 'bg-amber-500' },
		{ key: 'orange', label: 'Oranye', barClass: 'bg-orange-500' },
		{ key: 'rose', label: 'Merah', barClass: 'bg-rose-500' },
		{ key: 'primary', label: 'Aksen Tema', barClass: 'bg-primary' }
	];

	function barColorClass(color: SopBarColor): string {
		return COLOR_OPTIONS.find((c) => c.key === color)?.barClass ?? 'bg-primary';
	}

	function minutesToValueUnit(minutes: number): { value: number; unit: TimeUnit } {
		if (minutes >= 1440 && minutes % 1440 === 0) {
			return { value: minutes / 1440, unit: 'days' };
		}
		if (minutes >= 60 && minutes % 60 === 0) {
			return { value: minutes / 60, unit: 'hours' };
		}
		return { value: Math.max(1, minutes), unit: 'minutes' };
	}

	function valueUnitToMinutes(value: number, unit: TimeUnit): number {
		const num = Math.max(1, Math.round(Number(value) || 0));
		if (unit === 'days') return num * 1440;
		if (unit === 'hours') return num * 60;
		return num;
	}

	function formatMinutesLabel(minutes: number): string {
		if (minutes >= 1440 && minutes % 1440 === 0) return `≤ ${minutes / 1440} Hari`;
		if (minutes >= 60 && minutes % 60 === 0) return `≤ ${minutes / 60} Jam`;
		return `≤ ${minutes} Menit`;
	}

	let loading = $state(true);
	let saving = $state(false);
	let resetting = $state(false);
	let errorMessage = $state<string | null>(null);

	let targetValue = $state(24);
	let targetUnit = $state<TimeUnit>('hours');
	let categories = $state<EditableCategory[]>([]);
	let savedSnapshot = $state('');

	function makePayload() {
		return {
			target_minutes: valueUnitToMinutes(targetValue, targetUnit),
			categories: categories.map((c) => ({
				label: c.label.trim(),
				max_minutes: c.unbounded ? null : valueUnitToMinutes(c.value, c.unit),
				color: c.color
			}))
		};
	}

	const currentSnapshot = $derived(JSON.stringify(makePayload()));
	const isDirty = $derived(!loading && currentSnapshot !== savedSnapshot);

	const previewTargetLabel = $derived(
		formatMinutesLabel(valueUnitToMinutes(targetValue, targetUnit))
	);

	function applyServerConfig(res: SopConfig) {
		const tvu = minutesToValueUnit(res.target_minutes || 1440);
		targetValue = tvu.value;
		targetUnit = tvu.unit;
		categories = (res.categories ?? []).map((c, idx) => {
			if (c.max_minutes === null || c.max_minutes === undefined) {
				return {
					uid: `cat-${idx}-${Date.now()}`,
					label: c.label,
					unbounded: true,
					value: 3,
					unit: 'days',
					color: c.color || 'rose'
				};
			}
			const cvu = minutesToValueUnit(c.max_minutes);
			return {
				uid: `cat-${idx}-${Date.now()}`,
				label: c.label,
				unbounded: false,
				value: cvu.value,
				unit: cvu.unit,
				color: c.color || 'primary'
			};
		});
		savedSnapshot = JSON.stringify({
			target_minutes: valueUnitToMinutes(targetValue, targetUnit),
			categories: categories.map((c) => ({
				label: c.label.trim(),
				max_minutes: c.unbounded ? null : valueUnitToMinutes(c.value, c.unit),
				color: c.color
			}))
		});
	}

	async function loadConfig() {
		loading = true;
		errorMessage = null;
		try {
			const res = await api.get<SopConfig>('/api/v1/sla_reports/sop_config');
			applyServerConfig(res);
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal memuat pengaturan SOP pelayanan.';
		} finally {
			loading = false;
		}
	}

	function addCategory() {
		if (categories.length >= 5) return;
		const usedColors = new Set(categories.map((c) => c.color));
		const nextColor = COLOR_OPTIONS.find((c) => !usedColors.has(c.key))?.key ?? 'blue';
		const hasUnbounded = categories.some((c) => c.unbounded);

		const nextItem: EditableCategory = {
			uid: `cat-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
			label: hasUnbounded ? 'Kategori Baru' : '> Batas Sebelumnya',
			unbounded: !hasUnbounded,
			value: 12,
			unit: 'hours',
			color: nextColor
		};

		if (hasUnbounded) {
			// Insert before the unbounded category so order stays intuitive
			const idx = categories.findIndex((c) => c.unbounded);
			categories = [...categories.slice(0, idx), nextItem, ...categories.slice(idx)];
		} else {
			categories = [...categories, nextItem];
		}
	}

	function removeCategory(uid: string) {
		if (categories.length <= 1) return;
		categories = categories.filter((c) => c.uid !== uid);
	}

	function toggleUnbounded(uid: string, checked: boolean) {
		categories = categories.map((c) => {
			if (c.uid === uid) return { ...c, unbounded: checked };
			if (checked && c.unbounded) return { ...c, unbounded: false };
			return c;
		});
	}

	async function handleSave() {
		errorMessage = null;
		const payload = makePayload();
		if (payload.categories.some((c) => !c.label)) {
			errorMessage = 'Semua label kategori wajib diisi.';
			return;
		}

		saving = true;
		try {
			const res = await api.put<SopConfig>('/api/v1/sla_reports/sop_config', payload);
			applyServerConfig(res);
			toast.success('Pengaturan SOP pelayanan berhasil disimpan.');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal menyimpan pengaturan pelayanan.';
		} finally {
			saving = false;
		}
	}

	async function handleReset() {
		resetting = true;
		errorMessage = null;
		try {
			const res = await api.post<SopConfig>('/api/v1/sla_reports/sop_config/reset', {});
			applyServerConfig(res);
			toast.success('Pengaturan SOP pelayanan dikembalikan ke default.');
		} catch (err) {
			errorMessage = err instanceof ApiError ? err.message : 'Gagal mereset pengaturan pelayanan.';
		} finally {
			resetting = false;
		}
	}

	onMount(() => {
		void loadConfig();
	});
</script>

<svelte:head>
	<title>Pelayanan — Settings</title>
</svelte:head>

<div class="space-y-5">
	<!-- Header -->
	<div class="flex flex-wrap items-start justify-between gap-3">
		<div>
			<h2 class="text-xl font-bold tracking-tight">{i18n.locale === 'id' ? 'Pelayanan (SOP Waktu)' : 'Service Time (SOP Targets)'}</h2>
			<p class="text-sm text-muted-foreground">
				{i18n.locale === 'id'
					? 'Atur target utama dan kategori durasi pengerjaan (1–5 kategori) untuk laporan Waktu Pelayanan.'
					: 'Configure the primary target and resolution duration categories (1–5) for Service Time reports.'}
			</p>
		</div>
		<div class="flex items-center gap-2">
			<Button
				variant="outline"
				size="sm"
				disabled={loading || resetting || saving}
				onclick={handleReset}
			>
				<RotateCcw class="mr-1.5 size-3.5" />
				{resetting ? i18n.t('common.resetting') : i18n.t('common.resetDefault')}
			</Button>
			<Button size="sm" disabled={loading || saving || !isDirty} onclick={handleSave}>
				<Save class="mr-1.5 size-3.5" />
				{saving ? i18n.t('common.saving') : isDirty ? i18n.t('common.saveChanges') : i18n.t('common.saved')}
			</Button>
		</div>
	</div>

	{#if errorMessage}
		<div
			role="alert"
			class="flex items-center gap-2 rounded-xl border border-destructive/30 bg-destructive/10 px-4 py-3 text-sm text-destructive"
		>
			<AlertCircle class="size-4 shrink-0" />
			<span>{errorMessage}</span>
		</div>
	{/if}

	{#if loading}
		<Card.Root>
			<Card.Content class="flex items-center justify-center gap-2.5 py-14 text-sm text-muted-foreground">
				<Loader2 class="size-4 animate-spin text-primary" />
				<span>Memuat konfigurasi pelayanan...</span>
			</Card.Content>
		</Card.Root>
	{:else}
		<!-- 1. Target Utama -->
		<Card.Root>
			<Card.Header class="pb-3">
				<Card.Title class="flex items-center gap-2 text-sm font-semibold">
					<Clock class="size-4 text-primary" />
					{i18n.locale === 'id' ? 'Target Utama Tingkat Pelayanan' : 'Primary Service Level Target'}
				</Card.Title>
				<Card.Description class="text-xs">
					{i18n.locale === 'id'
						? 'Digunakan untuk menghitung persentase kepatuhan pada kartu Tingkat Pelayanan di halaman Waktu Pelayanan.'
						: 'Used to calculate the compliance percentage on the Service Level card in Service Time reports.'}
				</Card.Description>
			</Card.Header>
			<Card.Content>
				<div class="flex flex-wrap items-end gap-3">
					<div class="w-28 space-y-1.5">
						<Label for="sop-target-val" class="text-xs">{i18n.locale === 'id' ? 'Batas Waktu' : 'Time Limit'}</Label>
						<Input
							id="sop-target-val"
							type="number"
							min="1"
							bind:value={targetValue}
							class="h-9"
						/>
					</div>
					<div class="w-36 space-y-1.5">
						<Label for="sop-target-unit" class="text-xs">{i18n.locale === 'id' ? 'Satuan' : 'Unit'}</Label>
						<select
							id="sop-target-unit"
							bind:value={targetUnit}
							class="flex h-9 w-full rounded-md border border-input bg-background px-3 py-1 text-sm shadow-xs"
						>
							<option value="minutes">{i18n.locale === 'id' ? 'Menit' : 'Minutes'}</option>
							<option value="hours">{i18n.locale === 'id' ? 'Jam' : 'Hours'}</option>
							<option value="days">{i18n.locale === 'id' ? 'Hari' : 'Days'}</option>
						</select>
					</div>
					<Badge variant="outline" class="h-9 px-3 text-xs font-medium text-emerald-600 dark:text-emerald-400">
						{i18n.locale === 'id' ? 'Label Kartu: Tingkat Pelayanan' : 'Card Label: Service Level'} ({previewTargetLabel})
					</Badge>
				</div>
			</Card.Content>
		</Card.Root>

		<!-- 2. Kategori Durasi Pengerjaan (1 - 5) -->
		<Card.Root>
			<Card.Header class="pb-3">
				<div class="flex flex-wrap items-center justify-between gap-2">
					<div>
						<Card.Title class="text-sm font-semibold">
							{i18n.locale === 'id' ? 'Kategori Durasi Pengerjaan' : 'Resolution Duration Categories'} ({categories.length}/5)
						</Card.Title>
						<Card.Description class="text-xs">
							{i18n.locale === 'id'
								? 'Otomatis diurutkan dari durasi tercepat ke terlama saat disimpan. Minimal 1, maksimal 5 kategori.'
								: 'Automatically sorted from shortest to longest when saved. Minimum 1, maximum 5 categories.'}
						</Card.Description>
					</div>
					<Button
						type="button"
						variant="outline"
						size="sm"
						disabled={categories.length >= 5}
						onclick={addCategory}
					>
						<Plus class="mr-1.5 size-3.5" />
						{i18n.locale === 'id' ? 'Tambah Kategori' : 'Add Category'}
					</Button>
				</div>
			</Card.Header>
			<Card.Content class="space-y-3">
				{#each categories as cat, idx (cat.uid)}
					<div class="grid gap-3 rounded-xl border bg-muted/20 p-3.5 @xl:grid-cols-[1fr_110px_110px_140px_auto] @xl:items-end">
						<div class="space-y-1.5">
							<Label for="cat-label-{cat.uid}" class="text-xs">
								{i18n.locale === 'id' ? 'Label Kategori' : 'Category Label'} #{idx + 1}
							</Label>
							<Input
								id="cat-label-{cat.uid}"
								bind:value={cat.label}
								placeholder="Contoh: < 1 Jam"
								class="h-9 text-xs"
							/>
						</div>

						<div class="space-y-1.5">
							<Label for="cat-val-{cat.uid}" class="text-xs">{i18n.locale === 'id' ? 'Batas Maks.' : 'Max Limit'}</Label>
							<Input
								id="cat-val-{cat.uid}"
								type="number"
								min="1"
								disabled={cat.unbounded}
								bind:value={cat.value}
								class="h-9 text-xs"
							/>
						</div>

						<div class="space-y-1.5">
							<Label for="cat-unit-{cat.uid}" class="text-xs">{i18n.locale === 'id' ? 'Satuan' : 'Unit'}</Label>
							<select
								id="cat-unit-{cat.uid}"
								disabled={cat.unbounded}
								bind:value={cat.unit}
								class="flex h-9 w-full rounded-md border border-input bg-background px-2.5 py-1 text-xs shadow-xs disabled:opacity-50"
							>
								<option value="minutes">Menit</option>
								<option value="hours">Jam</option>
								<option value="days">Hari</option>
							</select>
						</div>

						<div class="space-y-1.5">
							<Label for="cat-color-{cat.uid}" class="text-xs">{i18n.locale === 'id' ? 'Warna Bar' : 'Bar Color'}</Label>
							<select
								id="cat-color-{cat.uid}"
								bind:value={cat.color}
								class="flex h-9 w-full rounded-md border border-input bg-background px-2.5 py-1 text-xs shadow-xs"
							>
								{#each COLOR_OPTIONS as opt (opt.key)}
									<option value={opt.key}>{opt.label}</option>
								{/each}
							</select>
						</div>

						<div class="flex items-center justify-end gap-2 @xl:pb-0.5">
							<label
								class="flex cursor-pointer items-center gap-1.5 text-[11px] whitespace-nowrap text-muted-foreground"
								title="Tandai sebagai kategori paling atas (di atas batas sebelumnya)"
							>
								<input
									type="checkbox"
									checked={cat.unbounded}
									onchange={(e) => toggleUnbounded(cat.uid, (e.currentTarget as HTMLInputElement).checked)}
									class="accent-primary"
								/>
								<span>{i18n.locale === 'id' ? 'Tanpa batas' : 'No limit'}</span>
							</label>
							<Button
								type="button"
								variant="ghost"
								size="icon"
								disabled={categories.length <= 1}
								onclick={() => removeCategory(cat.uid)}
								title={i18n.locale === 'id' ? 'Hapus kategori' : 'Delete category'}
								class="size-8 text-muted-foreground hover:text-destructive"
							>
								<Trash2 class="size-3.5" />
							</Button>
						</div>
					</div>
				{/each}
			</Card.Content>
		</Card.Root>

		<!-- 3. Live Preview -->
		<Card.Root>
			<Card.Header class="pb-3">
				<Card.Title class="text-sm font-semibold">{i18n.locale === 'id' ? 'Pratinjau Durasi Pengerjaan' : 'Duration Preview'}</Card.Title>
			</Card.Header>
			<Card.Content class="space-y-3">
				{#each categories as cat, idx (cat.uid)}
					{@const fakeWidth = Math.max(20, 100 - idx * 16)}
					<div class="space-y-1">
						<div class="flex justify-between text-xs">
							<span class="font-medium">{cat.label.trim() || `Kategori #${idx + 1}`}</span>
							<span class="text-muted-foreground">
								{cat.unbounded
									? 'Di atas batas sebelumnya'
									: formatMinutesLabel(valueUnitToMinutes(cat.value, cat.unit))}
							</span>
						</div>
						<div class="h-2.5 w-full overflow-hidden rounded-full bg-muted">
							<div
								class="h-full rounded-full transition-all {barColorClass(cat.color)}"
								style="width: {fakeWidth}%"
							></div>
						</div>
					</div>
				{/each}
			</Card.Content>
		</Card.Root>
	{/if}
</div>
