<script lang="ts">
	import {
		branding,
		getLogoIconSvg,
		type BrandingConfig
	} from '#lib/stores/branding.svelte.js';

	interface Props {
		size?: 'sm' | 'md' | 'lg';
		showText?: boolean;
		subtitle?: string;
		inverted?: boolean;
		configOverride?: Partial<BrandingConfig>;
	}

	let {
		size = 'md',
		showText = true,
		subtitle,
		inverted = false,
		configOverride
	}: Props = $props();

	const cfg = $derived<BrandingConfig>({
		...branding.config,
		...(configOverride ?? {})
	});

	const resolvedSubtitle = $derived(subtitle !== undefined ? subtitle : cfg.app_subtitle);
	const hasCustomImage = $derived(cfg.logo_mode === 'image' && Boolean(cfg.logo_data_url));

	const sizeBoxClass = $derived(
		size === 'sm' ? 'size-8' : size === 'lg' ? 'size-12' : 'size-9'
	);
	const radiusClass = $derived.by(() => {
		if (cfg.logo_shape === 'circle') return 'rounded-full';
		if (cfg.logo_shape === 'plain' || cfg.logo_shape === 'hexagon') return '';
		return size === 'sm' ? 'rounded-lg' : size === 'lg' ? 'rounded-2xl' : 'rounded-xl';
	});
	const iconClass = $derived(
		size === 'sm' ? 'size-4' : size === 'lg' ? 'size-6' : 'size-5'
	);
	const titleClass = $derived(
		size === 'sm' ? 'text-sm' : size === 'lg' ? 'text-2xl' : 'text-base'
	);
</script>

<div class="inline-flex items-center gap-2.5 select-none">
	{#if cfg.logo_shape === 'plain'}
		<div
			class="relative flex shrink-0 items-center justify-center transition-transform duration-300 group-hover:scale-105 {sizeBoxClass} {inverted
				? 'text-white'
				: 'text-primary'}"
		>
			{#if hasCustomImage}
				<img
					src={cfg.logo_data_url}
					alt={cfg.app_name}
					class="size-full object-contain"
				/>
			{:else}
				<svg
					viewBox="0 0 24 24"
					fill="none"
					xmlns="http://www.w3.org/2000/svg"
					class="size-6"
					aria-hidden="true"
				>
					{@html getLogoIconSvg(cfg.logo_icon)}
				</svg>
			{/if}
		</div>
	{:else if cfg.logo_shape === 'hexagon'}
		<div
			class="relative flex shrink-0 items-center justify-center transition-transform duration-300 group-hover:scale-105 {sizeBoxClass}"
		>
			<svg viewBox="0 0 36 36" class="absolute inset-0 size-full drop-shadow-xs" aria-hidden="true">
				<polygon
					points="18,1.5 32.5,9.8 32.5,26.2 18,34.5 3.5,26.2 3.5,9.8"
					fill={inverted ? '#FFFFFF' : 'var(--primary)'}
				/>
			</svg>
			{#if hasCustomImage}
				<img
					src={cfg.logo_data_url}
					alt={cfg.app_name}
					class="relative z-10 size-[62%] object-contain"
				/>
			{:else}
				<svg
					viewBox="0 0 24 24"
					fill="none"
					xmlns="http://www.w3.org/2000/svg"
					class="relative z-10 {iconClass} {inverted
						? 'text-primary'
						: 'text-primary-foreground'}"
					aria-hidden="true"
				>
					{@html getLogoIconSvg(cfg.logo_icon)}
				</svg>
			{/if}
		</div>
	{:else}
		<div
			class="relative flex shrink-0 items-center justify-center overflow-hidden shadow-sm transition-transform duration-300 group-hover:scale-105 {sizeBoxClass} {radiusClass} {inverted
				? 'bg-white text-primary'
				: 'bg-gradient-to-br from-primary to-brand-hover text-primary-foreground shadow-primary/25'}"
		>
			{#if hasCustomImage}
				<img
					src={cfg.logo_data_url}
					alt={cfg.app_name}
					class="size-full object-contain p-1"
				/>
			{:else}
				<svg
					viewBox="0 0 24 24"
					fill="none"
					xmlns="http://www.w3.org/2000/svg"
					class={iconClass}
					aria-hidden="true"
				>
					{@html getLogoIconSvg(cfg.logo_icon)}
				</svg>
			{/if}
		</div>
	{/if}

	{#if showText}
		<div class="min-w-0 leading-tight">
			<div
				class="truncate font-bold tracking-tight {titleClass} {inverted
					? 'text-white'
					: 'text-foreground'}"
			>
				{cfg.app_name}
			</div>
			{#if resolvedSubtitle}
				<div
					class="truncate text-[11px] font-medium {inverted
						? 'text-white/75'
						: 'text-muted-foreground'}"
				>
					{resolvedSubtitle}
				</div>
			{/if}
		</div>
	{/if}
</div>
