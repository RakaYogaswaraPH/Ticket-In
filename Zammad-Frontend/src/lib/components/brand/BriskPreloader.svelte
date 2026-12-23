<script lang="ts">
	import {
		branding,
		getLogoIconSvg,
		type BrandingConfig
	} from '#lib/stores/branding.svelte.js';

	interface Props {
		label?: string;
		embedded?: boolean;
		configOverride?: Partial<BrandingConfig>;
	}

	let { label, embedded = false, configOverride }: Props = $props();

	const cfg = $derived<BrandingConfig>({
		...branding.config,
		...(configOverride ?? {})
	});

	const resolvedLabel = $derived(label ?? cfg.preloader_text ?? 'Memuat portal...');
	const hasCustomImage = $derived(cfg.logo_mode === 'image' && Boolean(cfg.logo_data_url));
	const isLight = $derived(cfg.preloader_theme === 'light');
	const isBrandCanvas = $derived(cfg.preloader_theme === 'brand');

	// 6 outer honeycomb cells orbiting the center cell
	const outerCells = [
		{ cx: 60, cy: 24, delay: '0s', color: 'var(--primary)' },
		{ cx: 91, cy: 42, delay: '0.16s', color: 'var(--brand-secondary)' },
		{ cx: 91, cy: 78, delay: '0.32s', color: 'var(--brand-glow)' },
		{ cx: 60, cy: 96, delay: '0.48s', color: 'var(--primary)' },
		{ cx: 29, cy: 78, delay: '0.64s', color: 'var(--brand-tertiary)' },
		{ cx: 29, cy: 42, delay: '0.8s', color: 'var(--brand-secondary)' }
	];

	const matrixCells = [
		{ idx: 0, delay: '0s', color: 'var(--primary)' },
		{ idx: 1, delay: '0.12s', color: 'var(--brand-secondary)' },
		{ idx: 2, delay: '0.24s', color: 'var(--brand-tertiary)' },
		{ idx: 3, delay: '0.12s', color: 'var(--brand-secondary)' },
		{ idx: 4, delay: '0.24s', color: 'var(--primary)', center: true },
		{ idx: 5, delay: '0.36s', color: 'var(--brand-glow)' },
		{ idx: 6, delay: '0.24s', color: 'var(--brand-tertiary)' },
		{ idx: 7, delay: '0.36s', color: 'var(--brand-glow)' },
		{ idx: 8, delay: '0.48s', color: 'var(--primary)' }
	];

	const waveBars = [
		{ delay: '0s', color: 'var(--brand-tertiary)' },
		{ delay: '0.1s', color: 'var(--primary)' },
		{ delay: '0.2s', color: 'var(--brand-secondary)' },
		{ delay: '0.3s', color: 'var(--brand-glow)' },
		{ delay: '0.4s', color: 'var(--primary)' },
		{ delay: '0.3s', color: 'var(--brand-glow)' },
		{ delay: '0.2s', color: 'var(--brand-secondary)' },
		{ delay: '0.1s', color: 'var(--primary)' },
		{ delay: '0s', color: 'var(--brand-tertiary)' }
	];

	function hexPoints(cx: number, cy: number, r: number): string {
		const pts: string[] = [];
		for (let i = 0; i < 6; i++) {
			const angle = ((60 * i - 30) * Math.PI) / 180;
			pts.push(`${(cx + r * Math.cos(angle)).toFixed(2)},${(cy + r * Math.sin(angle)).toFixed(2)}`);
		}
		return pts.join(' ');
	}
</script>

<div
	class="pl-canvas-enter relative flex flex-col items-center justify-center overflow-hidden px-6 select-none {embedded
		? 'min-h-[235px] py-6'
		: 'min-h-screen'} {isLight ? 'bg-background text-foreground' : 'text-[#FAF9F6]'}"
	style={isBrandCanvas
		? 'background: radial-gradient(circle at 50% 38%, var(--brand-deep-bg) 0%, #101015 78%);'
		: !isLight
			? 'background: #121215;'
			: ''}
>
	<!-- Multi-hue ambient center glow -->
	<div
		class="pl-aura-enter pointer-events-none absolute rounded-full blur-[95px] {embedded ? 'size-52' : 'size-80'}"
		style="background: radial-gradient(circle, var(--primary) 0%, var(--brand-secondary) 60%, transparent 100%); opacity: {isLight
			? '0.16'
			: '0.24'};"
	></div>

	<!-- Subtle radial honeycomb texture when honeycomb style is selected -->
	{#if cfg.preloader_style === 'honeycomb'}
		<svg
			class="pointer-events-none absolute inset-0 size-full"
			style="mask-image: radial-gradient(circle at center, black 0%, transparent 58%); -webkit-mask-image: radial-gradient(circle at center, black 0%, transparent 58%);"
			aria-hidden="true"
		>
			<defs>
				<pattern id="pl-hc-bg" width="56" height="97" patternUnits="userSpaceOnUse">
					<path
						d="M28 0V16.17L56 32.33V64.67L28 80.83V97M0 32.33L28 16.17M0 64.67L28 80.83"
						fill="none"
						stroke={isLight ? '#18181B' : '#FFFFFF'}
						stroke-opacity={isLight ? '0.07' : '0.09'}
						stroke-width="1"
					/>
				</pattern>
			</defs>
			<rect width="100%" height="100%" fill="url(#pl-hc-bg)" />
		</svg>
	{/if}

	<!-- =========================================================================
	     5 CUSTOMIZABLE PRELOADER ANIMATION STYLES
	     ========================================================================= -->
	<div class="relative z-10 flex flex-col items-center {embedded ? 'gap-3.5' : 'gap-5'}">
		{#key cfg.preloader_style}
			<div class="pl-emblem-enter flex flex-col items-center">
		{#if cfg.preloader_style === 'honeycomb'}
			<!-- STYLE 1: Multi-Hue 7-Cell Honeycomb Cluster -->
			<div class="relative flex items-center justify-center {embedded ? 'size-22' : 'size-28'}">
				<svg viewBox="0 0 120 120" class="size-full overflow-visible" aria-hidden="true">
					{#each outerCells as cell (cell.delay)}
						<polygon
							points={hexPoints(cell.cx, cell.cy, 15.5)}
							class="pl-hex-cell"
							style="--cell-color: {cell.color}; --base-fill: {isLight
								? '#E4E4E7'
								: '#1C1C22'}; animation-delay: {cell.delay};"
						/>
					{/each}

					<polygon
						points={hexPoints(60, 60, 18.5)}
						fill={isLight ? '#FFFFFF' : '#18181D'}
						stroke="var(--primary)"
						stroke-width="1.75"
						stroke-linejoin="round"
					/>
					<polygon
						points={hexPoints(60, 60, 22)}
						fill="none"
						stroke="var(--brand-secondary)"
						stroke-width="1.6"
						stroke-linecap="round"
						stroke-dasharray="34 104"
						class="pl-hex-trace"
					/>

					{#if !hasCustomImage}
						<g transform="translate(49.2, 49.2) scale(0.9)" style="color: var(--primary);">
							{@html getLogoIconSvg(cfg.logo_icon)}
						</g>
					{/if}
				</svg>

				{#if hasCustomImage}
					<img
						src={cfg.logo_data_url}
						alt={cfg.app_name}
						class="pointer-events-none absolute size-6 object-contain"
					/>
				{/if}
			</div>
		{:else if cfg.preloader_style === 'orbital'}
			<!-- STYLE 2: Counter-Rotating Triple Orbital Radar Rings -->
			<div class="relative flex items-center justify-center {embedded ? 'size-22' : 'size-28'}">
				<svg viewBox="0 0 120 120" class="size-full overflow-visible" aria-hidden="true">
					<!-- Outer Ring + Satellite -->
					<g class="pl-orbit-cw">
						<circle
							cx="60"
							cy="60"
							r="48"
							fill="none"
							stroke="var(--primary)"
							stroke-opacity="0.22"
							stroke-width="1.25"
						/>
						<circle
							cx="60"
							cy="60"
							r="48"
							fill="none"
							stroke="var(--primary)"
							stroke-width="2.2"
							stroke-linecap="round"
							stroke-dasharray="58 245"
						/>
						<circle cx="60" cy="12" r="3.4" fill="var(--brand-glow)" />
					</g>

					<!-- Middle Counter-Rotating Ring -->
					<g class="pl-orbit-ccw">
						<circle
							cx="60"
							cy="60"
							r="35"
							fill="none"
							stroke="var(--brand-secondary)"
							stroke-opacity="0.2"
							stroke-width="1.2"
						/>
						<circle
							cx="60"
							cy="60"
							r="35"
							fill="none"
							stroke="var(--brand-secondary)"
							stroke-width="2"
							stroke-linecap="round"
							stroke-dasharray="42 180"
						/>
						<circle cx="95" cy="60" r="2.8" fill="var(--brand-secondary)" />
					</g>

					<!-- Core Emblem Circle -->
					<circle
						cx="60"
						cy="60"
						r="21"
						fill={isLight ? '#FFFFFF' : '#18181D'}
						stroke="var(--primary)"
						stroke-width="1.6"
					/>

					{#if !hasCustomImage}
						<g transform="translate(49.2, 49.2) scale(0.9)" style="color: var(--primary);">
							{@html getLogoIconSvg(cfg.logo_icon)}
						</g>
					{/if}
				</svg>

				{#if hasCustomImage}
					<img
						src={cfg.logo_data_url}
						alt={cfg.app_name}
						class="pointer-events-none absolute size-6 object-contain"
					/>
				{/if}
			</div>
		{:else if cfg.preloader_style === 'pulse_grid'}
			<!-- STYLE 3: 3x3 Cyber Matrix Diagonal Wave + Center Logo -->
			<div class="relative grid grid-cols-3 gap-2 p-2 {embedded ? 'size-22' : 'size-26'}">
				{#each matrixCells as cell (cell.idx)}
					{#if cell.center}
						<div
							class="flex items-center justify-center rounded-xl border border-primary shadow-sm {isLight
								? 'bg-white'
								: 'bg-[#18181D]'}"
						>
							{#if hasCustomImage}
								<img src={cfg.logo_data_url} alt={cfg.app_name} class="size-4 object-contain" />
							{:else}
								<svg viewBox="0 0 24 24" fill="none" class="size-4 text-primary">
									{@html getLogoIconSvg(cfg.logo_icon)}
								</svg>
							{/if}
						</div>
					{:else}
						<div
							class="pl-matrix-tile rounded-xl"
							style="--tile-color: {cell.color}; --tile-base: {isLight
								? 'rgba(24,24,27,0.08)'
								: 'rgba(255,255,255,0.08)'}; animation-delay: {cell.delay};"
						></div>
					{/if}
				{/each}
			</div>
		{:else if cfg.preloader_style === 'wave_bars'}
			<!-- STYLE 4: Floating Emblem + Multi-Hue Equalizer Wave -->
			<div class="flex flex-col items-center gap-3.5">
				<div
					class="pl-float-badge flex size-13 items-center justify-center rounded-2xl border border-primary/35 shadow-lg {isLight
						? 'bg-white'
						: 'bg-[#18181D]'}"
				>
					{#if hasCustomImage}
						<img src={cfg.logo_data_url} alt={cfg.app_name} class="size-7 object-contain" />
					{:else}
						<svg viewBox="0 0 24 24" fill="none" class="size-6 text-primary">
							{@html getLogoIconSvg(cfg.logo_icon)}
						</svg>
					{/if}
				</div>

				<div class="flex h-8 items-center gap-1.5">
					{#each waveBars as bar, idx (idx)}
						<span
							class="pl-wave-bar w-1.5 rounded-full"
							style="background: {bar.color}; animation-delay: {bar.delay};"
						></span>
					{/each}
				</div>
			</div>
		{:else}
			<!-- STYLE 5: Minimalist Precision Halo Spinner -->
			<div class="relative flex items-center justify-center {embedded ? 'size-18' : 'size-22'}">
				<svg viewBox="0 0 88 88" class="size-full" aria-hidden="true">
					<circle
						cx="44"
						cy="44"
						r="36"
						fill="none"
						stroke={isLight ? 'rgba(24,24,27,0.1)' : 'rgba(255,255,255,0.1)'}
						stroke-width="2.5"
					/>
					<circle
						cx="44"
						cy="44"
						r="36"
						fill="none"
						stroke="var(--primary)"
						stroke-width="2.5"
						stroke-linecap="round"
						stroke-dasharray="70 170"
						class="pl-orbit-cw"
					/>
				</svg>
				<div class="pointer-events-none absolute flex items-center justify-center">
					{#if hasCustomImage}
						<img src={cfg.logo_data_url} alt={cfg.app_name} class="size-7 object-contain" />
					{:else}
						<svg viewBox="0 0 24 24" fill="none" class="size-6 text-primary">
							{@html getLogoIconSvg(cfg.logo_icon)}
						</svg>
					{/if}
				</div>
			</div>
		{/if}
			</div>
		{/key}

		<!-- Brand Name, Subtitle & Slim Progress Bar -->
		<div class="pl-meta-enter flex flex-col items-center gap-2 text-center">
			<div
				class="flex items-center gap-2 text-base font-bold tracking-tight {isLight
					? 'text-foreground'
					: 'text-[#FAF9F6]'}"
			>
				<span>{cfg.app_name}</span>
				{#if cfg.app_subtitle}
					<span class="size-1 rounded-full bg-primary"></span>
					<span class="font-medium {isLight ? 'text-muted-foreground' : 'text-zinc-400'}">
						{cfg.app_subtitle}
					</span>
				{/if}
			</div>

			{#if cfg.preloader_style !== 'wave_bars'}
				<div
					class="h-0.5 w-32 overflow-hidden rounded-full {isLight ? 'bg-black/10' : 'bg-white/10'}"
				>
					<div
						class="pl-progress-bar h-full w-1/2 rounded-full"
						style="background: linear-gradient(90deg, var(--primary), var(--brand-secondary));"
					></div>
				</div>
			{/if}

			<span
				class="text-[11px] font-medium tracking-wide {isLight
					? 'text-muted-foreground'
					: 'text-zinc-400'}"
			>
				{resolvedLabel}
			</span>
		</div>
	</div>
</div>

<style>
	.pl-canvas-enter {
		animation: pl-fade-in 0.36s cubic-bezier(0.22, 1, 0.36, 1) both;
	}

	.pl-aura-enter {
		animation: pl-aura-bloom 0.75s cubic-bezier(0.16, 1, 0.3, 1) both;
	}

	.pl-emblem-enter {
		animation: pl-rise-scale 0.52s cubic-bezier(0.16, 1, 0.3, 1) 0.05s both;
	}

	.pl-meta-enter {
		animation: pl-rise-scale 0.56s cubic-bezier(0.16, 1, 0.3, 1) 0.14s both;
	}

	@keyframes pl-fade-in {
		from {
			opacity: 0;
		}
		to {
			opacity: 1;
		}
	}

	@keyframes pl-aura-bloom {
		from {
			opacity: 0;
			transform: scale(0.72);
		}
		to {
			transform: scale(1);
		}
	}

	@keyframes pl-rise-scale {
		from {
			opacity: 0;
			transform: translate3d(0, 12px, 0) scale(0.9);
		}
		to {
			opacity: 1;
			transform: translate3d(0, 0, 0) scale(1);
		}
	}

	.pl-hex-cell {
		fill: var(--base-fill, #1c1c22);
		stroke: rgba(255, 255, 255, 0.14);
		stroke-width: 1.2;
		transform-box: fill-box;
		transform-origin: center;
		animation: hex-wave 1.35s ease-in-out infinite;
	}

	.pl-hex-trace {
		animation: hex-dash 1.5s linear infinite;
	}

	.pl-orbit-cw {
		transform-origin: 50% 50%;
		animation: spin-cw 2.1s linear infinite;
	}

	.pl-orbit-ccw {
		transform-origin: 50% 50%;
		animation: spin-ccw 1.7s linear infinite;
	}

	.pl-matrix-tile {
		background: var(--tile-base);
		animation: matrix-pulse 1.3s ease-in-out infinite;
	}

	.pl-float-badge {
		animation: float-gentle 2s ease-in-out infinite;
	}

	.pl-wave-bar {
		height: 28%;
		animation: eq-bounce 1s ease-in-out infinite;
	}

	.pl-progress-bar {
		animation: bar-sweep 1.2s cubic-bezier(0.4, 0, 0.2, 1) infinite;
	}

	@keyframes hex-wave {
		0%,
		100% {
			fill: var(--base-fill, #1c1c22);
			opacity: 0.42;
			transform: scale(0.91);
		}
		42% {
			fill: var(--cell-color, var(--primary));
			stroke: var(--cell-color, var(--brand-glow));
			opacity: 0.96;
			transform: scale(1.02);
		}
	}

	@keyframes hex-dash {
		to {
			stroke-dashoffset: -138;
		}
	}

	@keyframes spin-cw {
		to {
			transform: rotate(360deg);
		}
	}

	@keyframes spin-ccw {
		to {
			transform: rotate(-360deg);
		}
	}

	@keyframes matrix-pulse {
		0%,
		100% {
			background: var(--tile-base);
			transform: scale(0.88);
		}
		45% {
			background: var(--tile-color);
			box-shadow: 0 0 14px var(--tile-color);
			transform: scale(1);
		}
	}

	@keyframes float-gentle {
		0%,
		100% {
			transform: translateY(0);
		}
		50% {
			transform: translateY(-4px);
		}
	}

	@keyframes eq-bounce {
		0%,
		100% {
			height: 26%;
			opacity: 0.45;
		}
		50% {
			height: 100%;
			opacity: 1;
		}
	}

	@keyframes bar-sweep {
		0% {
			transform: translateX(-110%);
		}
		100% {
			transform: translateX(210%);
		}
	}
</style>
