<script lang="ts">
	import { untrack } from 'svelte';
	import type { LoginPattern, LoginTheme } from '#lib/stores/branding.svelte.js';

	interface Props {
		pattern: LoginPattern;
		theme: LoginTheme;
		compact?: boolean;
	}

	let { pattern = 'honeycomb', theme = 'dark', compact = false }: Props = $props();

	const isDark = $derived(theme === 'dark');
	const uid = `lb-${Math.random().toString(36).slice(2, 8)}`;

	// =========================================================================
	// 1. ROAMING MULTI-COLOR HONEYCOMB ENGINE
	// =========================================================================
	interface ActiveHex {
		id: number;
		cx: number;
		cy: number;
		colorVar: string;
		peakOpacity: number;
		ripple: boolean;
	}

	const COLOR_VARS = [
		'var(--primary)',
		'var(--brand-secondary)',
		'var(--brand-tertiary)',
		'var(--brand-glow)'
	];

	let activeHexes = $state<ActiveHex[]>([]);
	let hexSeq = 0;

	// =========================================================================
	// 2. ROAMING ARCHITECTURAL GRID NODES & LASER BEAMS
	// =========================================================================
	interface ActiveGridCell {
		id: number;
		x: number;
		y: number;
		colorVar: string;
		isCrosshair: boolean;
	}

	interface GridBeam {
		id: number;
		horizontal: boolean;
		track: number;
		reverse: boolean;
		colorVar: string;
		duration: number;
	}

	let activeGridCells = $state<ActiveGridCell[]>([]);
	let gridBeams = $state<GridBeam[]>([]);
	let gridSeq = 0;

	// =========================================================================
	// 3. LIVING CONSTELLATION CANVAS (60fps floating & linking multi-hue nodes)
	// =========================================================================
	let containerEl = $state<HTMLDivElement | null>(null);
	let dotsCanvas = $state<HTMLCanvasElement | null>(null);

	const hexW = $derived(compact ? 36 : 56);
	const hexH = $derived(compact ? 62.35 : 97);
	const hexR = $derived(compact ? 19.8 : 31);
	const gridSize = $derived(compact ? 32 : 48);

	function hexPoints(cx: number, cy: number, r: number): string {
		const pts: string[] = [];
		for (let i = 0; i < 6; i++) {
			const angle = ((60 * i - 30) * Math.PI) / 180;
			pts.push(`${(cx + r * Math.cos(angle)).toFixed(1)},${(cy + r * Math.sin(angle)).toFixed(1)}`);
		}
		return pts.join(' ');
	}

	function hexCenter(col: number, row: number, w: number, h: number): { cx: number; cy: number } {
		const odd = ((row % 2) + 2) % 2 === 1;
		return {
			cx: col * w + (odd ? w / 2 : 0),
			cy: row * (h / 2)
		};
	}

	function randomHexNeighbor(col: number, row: number): { col: number; row: number } {
		const odd = ((row % 2) + 2) % 2 === 1;
		const neighbors = odd
			? [
					{ col: col - 1, row },
					{ col: col + 1, row },
					{ col, row: row - 1 },
					{ col: col + 1, row: row - 1 },
					{ col, row: row + 1 },
					{ col: col + 1, row: row + 1 }
				]
			: [
					{ col: col - 1, row },
					{ col: col + 1, row },
					{ col: col - 1, row: row - 1 },
					{ col, row: row - 1 },
					{ col: col - 1, row: row + 1 },
					{ col, row: row + 1 }
				];
		return neighbors[Math.floor(Math.random() * neighbors.length)];
	}

	// Honeycomb & Grid roaming schedulers (untracked writes prevent Svelte 5 effect cycles)
	$effect(() => {
		if (typeof window === 'undefined') return;
		const currentPattern = pattern;
		const dark = isDark;
		const w = hexW;
		const h = hexH;
		const gSize = gridSize;
		const isCompact = compact;

		return untrack(() => {
			if (currentPattern === 'honeycomb') {
				let hexBuffer: ActiveHex[] = [];
				const rect = containerEl?.getBoundingClientRect();
				const width = Math.max(rect?.width ?? (isCompact ? 640 : 1360), 320);
				const height = Math.max(rect?.height ?? (isCompact ? 240 : 820), 180);
				const maxCols = Math.max(6, Math.ceil(width / w));
				const maxRows = Math.max(5, Math.ceil(height / (h / 2)));

				const walkerCount = isCompact ? 3 : 6;
				const walkers = Array.from({ length: walkerCount }, (_, idx) => ({
					col: Math.floor(Math.random() * maxCols),
					row: Math.floor(Math.random() * maxRows),
					steps: idx * 2,
					colorIdx: idx % COLOR_VARS.length
				}));

				const spawnStep = () => {
					const additions: ActiveHex[] = [];
					for (const wk of walkers) {
						wk.steps += 1;
						if (
							wk.steps > 7 ||
							wk.col < 0 ||
							wk.col > maxCols ||
							wk.row < 0 ||
							wk.row > maxRows
						) {
							wk.col = 1 + Math.floor(Math.random() * Math.max(2, maxCols - 1));
							wk.row = 1 + Math.floor(Math.random() * Math.max(2, maxRows - 1));
							wk.steps = 0;
							wk.colorIdx = (wk.colorIdx + 1 + Math.floor(Math.random() * 2)) % COLOR_VARS.length;
						} else {
							const next = randomHexNeighbor(wk.col, wk.row);
							wk.col = next.col;
							wk.row = next.row;
							if (Math.random() < 0.45) {
								wk.colorIdx = (wk.colorIdx + 1) % COLOR_VARS.length;
							}
						}

						const { cx, cy } = hexCenter(wk.col, wk.row, w, h);
						hexSeq += 1;
						additions.push({
							id: hexSeq,
							cx,
							cy,
							colorVar: COLOR_VARS[wk.colorIdx],
							peakOpacity: dark ? 0.2 + Math.random() * 0.22 : 0.14 + Math.random() * 0.18,
							ripple: wk.steps % 3 === 0
						});
					}

					const cap = isCompact ? 14 : 28;
					hexBuffer = [...hexBuffer, ...additions].slice(-cap);
					activeHexes = hexBuffer;
				};

				spawnStep();
				spawnStep();
				const timer = setInterval(spawnStep, 680);
				return () => {
					clearInterval(timer);
					activeHexes = [];
				};
			}

			if (currentPattern === 'grid') {
				let cellBuffer: ActiveGridCell[] = [];
				let beamBuffer: GridBeam[] = [];

				const spawnGridActivity = () => {
					const rect = containerEl?.getBoundingClientRect();
					const width = Math.max(rect?.width ?? (isCompact ? 640 : 1360), 320);
					const height = Math.max(rect?.height ?? (isCompact ? 240 : 820), 180);
					const cols = Math.max(6, Math.floor(width / gSize));
					const rows = Math.max(4, Math.floor(height / gSize));

					const batchCount = isCompact ? 2 : 4;
					const nextCells: ActiveGridCell[] = [];
					for (let i = 0; i < batchCount; i++) {
						gridSeq += 1;
						nextCells.push({
							id: gridSeq,
							x: (1 + Math.floor(Math.random() * Math.max(2, cols - 1))) * gSize,
							y: (1 + Math.floor(Math.random() * Math.max(2, rows - 1))) * gSize,
							colorVar: COLOR_VARS[gridSeq % COLOR_VARS.length],
							isCrosshair: i % 2 === 0
						});
					}
					cellBuffer = [...cellBuffer, ...nextCells].slice(isCompact ? -10 : -20);
					activeGridCells = cellBuffer;

					gridSeq += 1;
					const horizontal = gridSeq % 2 === 0;
					const trackIndex = horizontal
						? 1 + Math.floor(Math.random() * Math.max(2, rows - 1))
						: 1 + Math.floor(Math.random() * Math.max(2, cols - 1));
					const newBeam: GridBeam = {
						id: gridSeq,
						horizontal,
						track: trackIndex * gSize,
						reverse: Math.random() > 0.5,
						colorVar: COLOR_VARS[(gridSeq + 1) % COLOR_VARS.length],
						duration: isCompact ? 2.4 : 3.4 + Math.random() * 1.4
					};
					beamBuffer = [...beamBuffer, newBeam].slice(isCompact ? -4 : -7);
					gridBeams = beamBuffer;
				};

				spawnGridActivity();
				const timer = setInterval(spawnGridActivity, 820);
				return () => {
					clearInterval(timer);
					activeGridCells = [];
					gridBeams = [];
				};
			}
		});
	});

	// Constellation Dots 60fps Canvas Engine
	$effect(() => {
		if (typeof window === 'undefined' || pattern !== 'dots' || !dotsCanvas || !containerEl) return;

		const canvas = dotsCanvas;
		const host = containerEl;
		const ctx = canvas.getContext('2d');
		if (!ctx) return;

		let width = 1;
		let height = 1;
		const dpr = Math.min(window.devicePixelRatio || 1, 2);

		const readPalette = (): string[] => {
			const styles = getComputedStyle(document.documentElement);
			const p1 = styles.getPropertyValue('--primary').trim() || '#FF3E00';
			const p2 = styles.getPropertyValue('--brand-secondary').trim() || p1;
			const p3 = styles.getPropertyValue('--brand-tertiary').trim() || p1;
			const p4 = styles.getPropertyValue('--brand-glow').trim() || p1;
			return [p1, p2, p3, p4];
		};

		let palette = readPalette();
		const paletteTimer = setInterval(() => {
			palette = readPalette();
		}, 900);

		const resize = () => {
			const r = host.getBoundingClientRect();
			width = Math.max(1, r.width);
			height = Math.max(1, r.height);
			canvas.width = Math.round(width * dpr);
			canvas.height = Math.round(height * dpr);
			ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
		};
		resize();

		const count = compact ? 18 : 38;
		const linkDist = compact ? 95 : 155;
		const nodes = Array.from({ length: count }, (_, i) => {
			const speed = (compact ? 0.28 : 0.42) + Math.random() * 0.38;
			const angle = Math.random() * Math.PI * 2;
			return {
				x: Math.random() * width,
				y: Math.random() * height,
				vx: Math.cos(angle) * speed,
				vy: Math.sin(angle) * speed,
				r: (compact ? 1.6 : 2.1) + (i % 3) * 0.65,
				colorIndex: i % 4,
				phase: Math.random() * Math.PI * 2
			};
		});

		const ro = new ResizeObserver(resize);
		ro.observe(host);

		let rafId = 0;
		const render = (now: number) => {
			ctx.clearRect(0, 0, width, height);
			const darkMode = theme === 'dark';

			for (const n of nodes) {
				n.x += n.vx;
				n.y += n.vy;
				if (n.x < -12) n.x = width + 12;
				else if (n.x > width + 12) n.x = -12;
				if (n.y < -12) n.y = height + 12;
				else if (n.y > height + 12) n.y = -12;
			}

			// Draw constellation edges between nearby roaming nodes
			for (let i = 0; i < nodes.length; i++) {
				const a = nodes[i];
				for (let j = i + 1; j < nodes.length; j++) {
					const b = nodes[j];
					const dx = a.x - b.x;
					const dy = a.y - b.y;
					const dist = Math.hypot(dx, dy);
					if (dist < linkDist) {
						const alpha = (1 - dist / linkDist) * (darkMode ? 0.36 : 0.28);
						ctx.strokeStyle = palette[a.colorIndex];
						ctx.globalAlpha = alpha;
						ctx.lineWidth = compact ? 0.9 : 1.15;
						ctx.beginPath();
						ctx.moveTo(a.x, a.y);
						ctx.lineTo(b.x, b.y);
						ctx.stroke();
					}
				}
			}

			// Draw glowing multi-hue nodes
			for (const n of nodes) {
				const pulse = 0.65 + 0.35 * Math.sin(now * 0.0028 + n.phase);
				const col = palette[n.colorIndex];

				ctx.globalAlpha = (darkMode ? 0.22 : 0.16) * pulse;
				ctx.fillStyle = col;
				ctx.beginPath();
				ctx.arc(n.x, n.y, n.r * 2.9, 0, Math.PI * 2);
				ctx.fill();

				ctx.globalAlpha = (darkMode ? 0.88 : 0.78) * pulse;
				ctx.fillStyle = col;
				ctx.beginPath();
				ctx.arc(n.x, n.y, n.r, 0, Math.PI * 2);
				ctx.fill();
			}

			ctx.globalAlpha = 1;
			rafId = requestAnimationFrame(render);
		};

		rafId = requestAnimationFrame(render);

		return () => {
			cancelAnimationFrame(rafId);
			clearInterval(paletteTimer);
			ro.disconnect();
		};
	});

	// Floating bokeh sparks for Clean Ambient (Aurora)
	const auroraSparks = Array.from({ length: 14 }, (_, i) => ({
		id: i,
		left: `${8 + ((i * 19) % 84)}%`,
		top: `${12 + ((i * 29) % 76)}%`,
		size: 4 + (i % 4) * 3,
		delay: `${(i * 0.55).toFixed(2)}s`,
		duration: `${5.5 + (i % 4) * 1.4}s`,
		colorVar: COLOR_VARS[i % COLOR_VARS.length]
	}));
</script>

<div bind:this={containerEl} class="pointer-events-none absolute inset-0 overflow-hidden" aria-hidden="true">
	<!-- Dynamic Multi-Hue Ambient Glows (Always Alive) -->
	<div
		class="lb-orb-a absolute -top-24 left-1/4 rounded-full blur-[110px] {compact
			? 'size-52 opacity-30'
			: 'size-[460px] opacity-22'}"
		style="background: var(--primary);"
	></div>
	<div
		class="lb-orb-b absolute -right-20 -bottom-24 rounded-full blur-[115px] {compact
			? 'size-48 opacity-28'
			: 'size-[430px] opacity-20'}"
		style="background: var(--brand-secondary);"
	></div>
	<div
		class="lb-orb-c absolute top-1/2 -left-20 rounded-full blur-[110px] {compact
			? 'size-44 opacity-24'
			: 'size-[380px] opacity-16'}"
		style="background: var(--brand-tertiary);"
	></div>

	{#if pattern === 'honeycomb'}
		<svg
			class="absolute inset-0 size-full"
			style="mask-image: radial-gradient(ellipse 88% 84% at 50% 50%, black 30%, rgba(0,0,0,0.5) 72%, transparent 100%); -webkit-mask-image: radial-gradient(ellipse 88% 84% at 50% 50%, black 30%, rgba(0,0,0,0.5) 72%, transparent 100%);"
		>
			<defs>
				<pattern id="{uid}-hc" width={hexW} height={hexH} patternUnits="userSpaceOnUse">
					{#if compact}
						<path
							d="M18 0V10.39L36 20.78V41.57L18 51.96V62.35M0 20.78L18 10.39M0 41.57L18 51.96"
							fill="none"
							stroke={isDark ? '#FFFFFF' : '#18181B'}
							stroke-opacity={isDark ? '0.09' : '0.07'}
							stroke-width="1"
						/>
					{:else}
						<path
							d="M28 0V16.17L56 32.33V64.67L28 80.83V97M0 32.33L28 16.17M0 64.67L28 80.83"
							fill="none"
							stroke={isDark ? '#FFFFFF' : '#18181B'}
							stroke-opacity={isDark ? '0.088' : '0.07'}
							stroke-width="1"
						/>
					{/if}
				</pattern>
			</defs>

			<rect width="100%" height="100%" fill="url(#{uid}-hc)" />

			{#each activeHexes as hx (hx.id)}
				<g class="lb-hex-spawn" style="--peak-op: {hx.peakOpacity};">
					<polygon
						points={hexPoints(hx.cx, hx.cy, hexR)}
						fill={hx.colorVar}
						stroke={hx.colorVar}
						stroke-width="1.35"
					/>
					{#if hx.ripple}
						<polygon
							points={hexPoints(hx.cx, hx.cy, hexR)}
							fill="none"
							stroke={hx.colorVar}
							stroke-width="1.4"
							class="lb-hex-ripple"
						/>
					{/if}
				</g>
			{/each}
		</svg>
	{:else if pattern === 'grid'}
		<svg
			class="absolute inset-0 size-full"
			style="mask-image: radial-gradient(ellipse 88% 84% at 50% 50%, black 32%, rgba(0,0,0,0.5) 75%, transparent 100%); -webkit-mask-image: radial-gradient(ellipse 88% 84% at 50% 50%, black 32%, rgba(0,0,0,0.5) 75%, transparent 100%);"
		>
			<defs>
				<pattern id="{uid}-grid" width={gridSize} height={gridSize} patternUnits="userSpaceOnUse">
					<path
						d="M {gridSize} 0 L 0 0 0 {gridSize}"
						fill="none"
						stroke={isDark ? '#FFFFFF' : '#18181B'}
						stroke-opacity={isDark ? '0.08' : '0.065'}
						stroke-width="1"
					/>
				</pattern>
			</defs>

			<rect width="100%" height="100%" fill="url(#{uid}-grid)" />

			<!-- Roaming Illuminated Grid Cells & Radar Crosshairs -->
			{#each activeGridCells as cell (cell.id)}
				<g class="lb-grid-spawn">
					<rect
						x={cell.x}
						y={cell.y}
						width={gridSize}
						height={gridSize}
						fill={cell.colorVar}
						fill-opacity={isDark ? '0.18' : '0.13'}
						stroke={cell.colorVar}
						stroke-opacity="0.5"
						stroke-width="1"
					/>
					{#if cell.isCrosshair}
						<circle cx={cell.x} cy={cell.y} r="3" fill={cell.colorVar} />
						<circle
							cx={cell.x}
							cy={cell.y}
							r="3"
							fill="none"
							stroke={cell.colorVar}
							stroke-width="1.3"
							class="lb-node-ping"
						/>
					{/if}
				</g>
			{/each}
		</svg>

		<!-- Traveling Laser Light Beams Along Grid Lines -->
		{#each gridBeams as beam (beam.id)}
			{#if beam.horizontal}
				<div
					class="lb-beam-h absolute left-0 h-[2px] w-44 rounded-full"
					class:lb-beam-h-rev={beam.reverse}
					style="top: {beam.track}px; background: linear-gradient(90deg, transparent, {beam.colorVar}, transparent); animation-duration: {beam.duration}s;"
				></div>
			{:else}
				<div
					class="lb-beam-v absolute top-0 h-44 w-[2px] rounded-full"
					class:lb-beam-v-rev={beam.reverse}
					style="left: {beam.track}px; background: linear-gradient(180deg, transparent, {beam.colorVar}, transparent); animation-duration: {beam.duration}s;"
				></div>
			{/if}
		{/each}
	{:else if pattern === 'dots'}
		<!-- Subtle Base Matrix + 60fps Interactive Constellation Canvas -->
		<svg class="absolute inset-0 size-full opacity-55">
			<defs>
				<pattern
					id="{uid}-dots"
					width={compact ? 22 : 28}
					height={compact ? 22 : 28}
					patternUnits="userSpaceOnUse"
				>
					<circle
						cx="2"
						cy="2"
						r="1.05"
						fill={isDark ? '#FFFFFF' : '#18181B'}
						fill-opacity={isDark ? '0.16' : '0.13'}
					/>
				</pattern>
			</defs>
			<rect width="100%" height="100%" fill="url(#{uid}-dots)" />
		</svg>
		<canvas bind:this={dotsCanvas} class="absolute inset-0 size-full"></canvas>
	{:else}
		<!-- Clean Ambient Aurora: Multi-Hue Orbiting Ribbons + Floating Light Sparks -->
		<div
			class="lb-aurora-wave absolute top-1/3 left-1/2 -translate-x-1/2 -translate-y-1/2 rounded-full blur-[95px] {compact
				? 'h-32 w-72 opacity-35'
				: 'h-72 w-[680px] opacity-28'}"
			style="background: linear-gradient(120deg, var(--primary), var(--brand-secondary), var(--brand-tertiary));"
		></div>

		{#each auroraSparks as sp (sp.id)}
			<span
				class="lb-spark absolute rounded-full"
				style="left: {sp.left}; top: {sp.top}; width: {sp.size}px; height: {sp.size}px; background: {sp.colorVar}; box-shadow: 0 0 14px {sp.colorVar}; animation-delay: {sp.delay}; animation-duration: {sp.duration};"
			></span>
		{/each}
	{/if}
</div>

<style>
	.lb-orb-a {
		animation: orb-drift-a 11s ease-in-out infinite alternate;
	}
	.lb-orb-b {
		animation: orb-drift-b 13s ease-in-out infinite alternate;
	}
	.lb-orb-c {
		animation: orb-drift-c 15s ease-in-out infinite alternate;
	}

	.lb-hex-spawn polygon:first-child {
		fill-opacity: 0;
		stroke-opacity: 0;
		transform-box: fill-box;
		transform-origin: center;
		animation: hex-life 2.7s cubic-bezier(0.22, 1, 0.36, 1) forwards;
	}

	.lb-hex-ripple {
		transform-box: fill-box;
		transform-origin: center;
		animation: hex-ripple-out 2.1s cubic-bezier(0.16, 1, 0.3, 1) forwards;
	}

	.lb-grid-spawn {
		opacity: 0;
		animation: grid-cell-life 2.6s ease-out forwards;
	}

	.lb-node-ping {
		transform-box: fill-box;
		transform-origin: center;
		animation: node-ping 1.8s cubic-bezier(0, 0, 0.2, 1) forwards;
	}

	.lb-beam-h {
		animation: beam-slide-h 3.4s cubic-bezier(0.37, 0, 0.63, 1) forwards;
	}
	.lb-beam-h-rev {
		animation-name: beam-slide-h-rev;
	}

	.lb-beam-v {
		animation: beam-slide-v 3.4s cubic-bezier(0.37, 0, 0.63, 1) forwards;
	}
	.lb-beam-v-rev {
		animation-name: beam-slide-v-rev;
	}

	.lb-aurora-wave {
		animation: aurora-morph 9s ease-in-out infinite alternate;
	}

	.lb-spark {
		opacity: 0;
		animation: spark-float 6s ease-in-out infinite;
	}

	@keyframes hex-life {
		0% {
			fill-opacity: 0;
			stroke-opacity: 0;
			transform: scale(0.84);
		}
		28% {
			fill-opacity: var(--peak-op, 0.28);
			stroke-opacity: 0.72;
			transform: scale(1);
		}
		100% {
			fill-opacity: 0;
			stroke-opacity: 0;
			transform: scale(0.95);
		}
	}

	@keyframes hex-ripple-out {
		0% {
			stroke-opacity: 0.75;
			transform: scale(0.95);
		}
		100% {
			stroke-opacity: 0;
			transform: scale(1.48);
		}
	}

	@keyframes grid-cell-life {
		0% {
			opacity: 0;
		}
		25% {
			opacity: 1;
		}
		100% {
			opacity: 0;
		}
	}

	@keyframes node-ping {
		0% {
			stroke-opacity: 0.9;
			transform: scale(1);
		}
		100% {
			stroke-opacity: 0;
			transform: scale(5.5);
		}
	}

	@keyframes beam-slide-h {
		0% {
			transform: translateX(-200px);
			opacity: 0;
		}
		15% {
			opacity: 0.95;
		}
		85% {
			opacity: 0.95;
		}
		100% {
			transform: translateX(115vw);
			opacity: 0;
		}
	}

	@keyframes beam-slide-h-rev {
		0% {
			transform: translateX(115vw);
			opacity: 0;
		}
		15% {
			opacity: 0.95;
		}
		85% {
			opacity: 0.95;
		}
		100% {
			transform: translateX(-200px);
			opacity: 0;
		}
	}

	@keyframes beam-slide-v {
		0% {
			transform: translateY(-200px);
			opacity: 0;
		}
		15% {
			opacity: 0.95;
		}
		85% {
			opacity: 0.95;
		}
		100% {
			transform: translateY(115vh);
			opacity: 0;
		}
	}

	@keyframes beam-slide-v-rev {
		0% {
			transform: translateY(115vh);
			opacity: 0;
		}
		15% {
			opacity: 0.95;
		}
		85% {
			opacity: 0.95;
		}
		100% {
			transform: translateY(-200px);
			opacity: 0;
		}
	}

	@keyframes orb-drift-a {
		0% {
			transform: translate(0, 0) scale(1);
		}
		100% {
			transform: translate(90px, 55px) scale(1.16);
		}
	}

	@keyframes orb-drift-b {
		0% {
			transform: translate(0, 0) scale(1);
		}
		100% {
			transform: translate(-85px, -60px) scale(1.18);
		}
	}

	@keyframes orb-drift-c {
		0% {
			transform: translate(0, -40%) scale(0.95);
		}
		100% {
			transform: translate(110px, -15%) scale(1.14);
		}
	}

	@keyframes aurora-morph {
		0% {
			transform: translate(-55%, -55%) rotate(-6deg) scaleX(0.92);
		}
		100% {
			transform: translate(-45%, -42%) rotate(8deg) scaleX(1.14);
		}
	}

	@keyframes spark-float {
		0%,
		100% {
			opacity: 0;
			transform: translateY(14px) scale(0.7);
		}
		45% {
			opacity: 0.75;
			transform: translateY(-16px) scale(1.1);
		}
	}
</style>
