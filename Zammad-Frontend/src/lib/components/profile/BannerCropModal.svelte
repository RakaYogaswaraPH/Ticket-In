<script lang="ts">
	import { fade, scale } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { Button } from '#lib/components/ui/button/index.js';
	import {
		FlipHorizontal2,
		FlipVertical2,
		Move,
		RotateCcw,
		RotateCw,
		X,
		ZoomIn
	} from '@lucide/svelte';

	let {
		src,
		onCancel,
		onApply
	}: {
		src: string;
		onCancel: () => void;
		onApply: (dataUrl: string) => void;
	} = $props();

	const OUT_W = 1200;
	const OUT_H = 340;
	const ASPECT = OUT_W / OUT_H;

	let stageEl = $state<HTMLDivElement | null>(null);
	let imgEl = $state<HTMLImageElement | null>(null);
	let naturalW = $state(0);
	let naturalH = $state(0);
	let frameW = $state(640);
	let frameH = $state(Math.round(640 / ASPECT));

	let zoom = $state(1);
	let rotation = $state(0); // 0, 90, 180, 270
	let flipX = $state(false);
	let flipY = $state(false);
	let offsetX = $state(0);
	let offsetY = $state(0);

	let dragging = $state(false);
	let dragStartX = 0;
	let dragStartY = 0;
	let dragOriginX = 0;
	let dragOriginY = 0;
	let exporting = $state(false);

	function measureFrame() {
		if (!stageEl) return;
		const rect = stageEl.getBoundingClientRect();
		const nextW = Math.max(240, rect.width - 32);
		const nextH = nextW / ASPECT;
		frameW = nextW;
		frameH = nextH;
		clampOffset();
	}

	const isQuarterTurn = $derived(Math.abs(rotation) % 180 === 90);
	const effW = $derived(isQuarterTurn ? naturalH : naturalW);
	const effH = $derived(isQuarterTurn ? naturalW : naturalH);

	const coverScale = $derived.by(() => {
		if (effW <= 0 || effH <= 0) return 1;
		return Math.max(frameW / effW, frameH / effH);
	});

	const renderScale = $derived(coverScale * zoom);

	function clampOffset() {
		if (effW <= 0 || effH <= 0) return;
		const dispW = effW * renderScale;
		const dispH = effH * renderScale;
		const maxX = Math.max(0, (dispW - frameW) / 2);
		const maxY = Math.max(0, (dispH - frameH) / 2);
		if (offsetX > maxX) offsetX = maxX;
		if (offsetX < -maxX) offsetX = -maxX;
		if (offsetY > maxY) offsetY = maxY;
		if (offsetY < -maxY) offsetY = -maxY;
	}

	$effect(() => {
		void zoom;
		void rotation;
		void frameW;
		void frameH;
		clampOffset();
	});

	$effect(() => {
		if (!stageEl) return;
		measureFrame();
		const ro = new ResizeObserver(() => measureFrame());
		ro.observe(stageEl);
		return () => ro.disconnect();
	});

	function handleImgLoad(e: Event) {
		const target = e.currentTarget as HTMLImageElement;
		naturalW = target.naturalWidth;
		naturalH = target.naturalHeight;
		offsetX = 0;
		offsetY = 0;
		zoom = 1;
		measureFrame();
	}

	function handlePointerDown(e: PointerEvent) {
		if (e.button !== 0) return;
		dragging = true;
		dragStartX = e.clientX;
		dragStartY = e.clientY;
		dragOriginX = offsetX;
		dragOriginY = offsetY;
		(e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
	}

	function handlePointerMove(e: PointerEvent) {
		if (!dragging) return;
		offsetX = dragOriginX + (e.clientX - dragStartX);
		offsetY = dragOriginY + (e.clientY - dragStartY);
		clampOffset();
	}

	function handlePointerUp() {
		dragging = false;
	}

	function rotateBy(deg: number) {
		rotation = (rotation + deg + 360) % 360;
	}

	function resetCrop() {
		zoom = 1;
		rotation = 0;
		flipX = false;
		flipY = false;
		offsetX = 0;
		offsetY = 0;
	}

	function handleApply() {
		if (!imgEl || naturalW <= 0 || naturalH <= 0) return;
		exporting = true;
		try {
			const canvas = document.createElement('canvas');
			canvas.width = OUT_W;
			canvas.height = OUT_H;
			const ctx = canvas.getContext('2d');
			if (!ctx) return;

			ctx.imageSmoothingEnabled = true;
			ctx.imageSmoothingQuality = 'high';

			const ratio = OUT_W / frameW;
			ctx.translate(OUT_W / 2 + offsetX * ratio, OUT_H / 2 + offsetY * ratio);
			ctx.rotate((rotation * Math.PI) / 180);
			ctx.scale(
				(flipX ? -1 : 1) * renderScale * ratio,
				(flipY ? -1 : 1) * renderScale * ratio
			);
			ctx.drawImage(imgEl, -naturalW / 2, -naturalH / 2, naturalW, naturalH);

			let dataUrl = canvas.toDataURL('image/webp', 0.86);
			if (!dataUrl.startsWith('data:image/webp')) {
				dataUrl = canvas.toDataURL('image/jpeg', 0.86);
			}
			const mime = dataUrl.startsWith('data:image/webp') ? 'image/webp' : 'image/jpeg';
			let q = 0.8;
			while (dataUrl.length > 900_000 && q >= 0.56) {
				dataUrl = canvas.toDataURL(mime, q);
				q -= 0.08;
			}
			onApply(dataUrl);
		} finally {
			exporting = false;
		}
	}
</script>

<div
	transition:fade={{ duration: 150 }}
	class="fixed inset-0 z-[70] flex items-center justify-center bg-black/65 p-4 backdrop-blur-xs"
	role="dialog"
	aria-modal="true"
	aria-label="Atur posisi dan crop gambar banner"
>
	<div
		transition:scale={{ start: 0.96, duration: 200, easing: cubicOut }}
		class="flex max-h-[90dvh] w-full max-w-4xl flex-col overflow-y-auto rounded-2xl border bg-card shadow-2xl"
	>
		<!-- Modal Header -->
		<div class="flex items-center justify-between border-b px-5 py-3.5">
			<div>
				<h3 class="text-sm font-semibold text-foreground">Atur Posisi Banner</h3>
				<p class="text-xs text-muted-foreground">
					Geser gambar di dalam bingkai untuk memilih bagian terbaik.
				</p>
			</div>
			<button
				type="button"
				onclick={onCancel}
				aria-label="Tutup"
				class="rounded-lg p-1.5 text-muted-foreground transition-colors hover:bg-muted hover:text-foreground"
			>
				<X class="size-4" />
			</button>
		</div>

		<!-- Body: Crop Stage + Controls -->
		<div class="grid md:grid-cols-[1fr_240px]">
			<!-- Stage -->
			<div
				bind:this={stageEl}
				class="relative flex min-h-[260px] select-none items-center justify-center overflow-hidden bg-zinc-950 p-4 sm:min-h-[320px]"
			>
				<!-- Interactive Pan Frame -->
				<div
					role="application"
					aria-label="Area crop banner"
					onpointerdown={handlePointerDown}
					onpointermove={handlePointerMove}
					onpointerup={handlePointerUp}
					onpointercancel={handlePointerUp}
					style="width: {frameW}px; height: {frameH}px;"
					class="relative touch-none overflow-hidden rounded-lg border-2 border-white/90 shadow-2xl {dragging
						? 'cursor-grabbing'
						: 'cursor-grab'}"
				>
					<img
						bind:this={imgEl}
						{src}
						alt="Pratinjau crop banner"
						onload={handleImgLoad}
						draggable="false"
						style="
							width: {naturalW}px;
							height: {naturalH}px;
							max-width: none;
							transform: translate(-50%, -50%) translate3d({offsetX}px, {offsetY}px, 0) rotate({rotation}deg) scale({flipX ? -renderScale : renderScale}, {flipY ? -renderScale : renderScale});
						"
						class="pointer-events-none absolute top-1/2 left-1/2 origin-center will-change-transform"
					/>
					<!-- Subtle rule-of-thirds overlay -->
					<div class="pointer-events-none absolute inset-0 grid grid-cols-3 grid-rows-3">
						<div class="border-r border-b border-white/15"></div>
						<div class="border-r border-b border-white/15"></div>
						<div class="border-b border-white/15"></div>
						<div class="border-r border-b border-white/15"></div>
						<div class="border-r border-b border-white/15"></div>
						<div class="border-b border-white/15"></div>
						<div class="border-r border-white/15"></div>
						<div class="border-r border-white/15"></div>
						<div></div>
					</div>
				</div>

				<div class="pointer-events-none absolute bottom-3 left-1/2 flex -translate-x-1/2 items-center gap-1.5 rounded-full bg-black/60 px-3 py-1 text-[11px] font-medium text-white/90 backdrop-blur-xs">
					<Move class="size-3" />
					<span>Seret untuk mengatur posisi</span>
				</div>
			</div>

			<!-- Right Controls (Crop Only) -->
			<div class="flex flex-col justify-between gap-5 border-t bg-card p-4 md:border-t-0 md:border-l">
				<div class="space-y-4">
					<div>
						<p class="mb-2 text-xs font-semibold text-foreground">Putar &amp; Balik</p>
						<div class="grid grid-cols-4 gap-1.5">
							<button
								type="button"
								onclick={() => rotateBy(-90)}
								title="Putar kiri 90°"
								class="flex h-9 items-center justify-center rounded-lg border bg-background text-foreground transition-colors hover:border-primary/50 hover:bg-muted"
							>
								<RotateCcw class="size-4" />
							</button>
							<button
								type="button"
								onclick={() => rotateBy(90)}
								title="Putar kanan 90°"
								class="flex h-9 items-center justify-center rounded-lg border bg-background text-foreground transition-colors hover:border-primary/50 hover:bg-muted"
							>
								<RotateCw class="size-4" />
							</button>
							<button
								type="button"
								onclick={() => (flipX = !flipX)}
								title="Balik horizontal"
								class="flex h-9 items-center justify-center rounded-lg border transition-colors {flipX
									? 'border-primary bg-primary/10 text-primary'
									: 'bg-background text-foreground hover:border-primary/50 hover:bg-muted'}"
							>
								<FlipHorizontal2 class="size-4" />
							</button>
							<button
								type="button"
								onclick={() => (flipY = !flipY)}
								title="Balik vertikal"
								class="flex h-9 items-center justify-center rounded-lg border transition-colors {flipY
									? 'border-primary bg-primary/10 text-primary'
									: 'bg-background text-foreground hover:border-primary/50 hover:bg-muted'}"
							>
								<FlipVertical2 class="size-4" />
							</button>
						</div>
					</div>

					<div class="space-y-2">
						<div class="flex items-center justify-between text-xs">
							<span class="flex items-center gap-1.5 font-semibold text-foreground">
								<ZoomIn class="size-3.5 text-primary" />
								Zoom
							</span>
							<span class="font-mono text-[11px] text-muted-foreground">
								{zoom.toFixed(2)}×
							</span>
						</div>
						<input
							type="range"
							min="1"
							max="3"
							step="0.01"
							bind:value={zoom}
							class="w-full accent-primary"
						/>
					</div>

					<Button
						type="button"
						variant="ghost"
						size="sm"
						onclick={resetCrop}
						class="h-8 w-full text-xs text-muted-foreground hover:text-foreground"
					>
						Reset Posisi
					</Button>
				</div>
			</div>
		</div>

		<!-- Footer -->
		<div class="flex items-center justify-end gap-2 border-t bg-muted/20 px-5 py-3">
			<Button type="button" variant="outline" size="sm" onclick={onCancel}>
				Batal
			</Button>
			<Button type="button" size="sm" disabled={exporting} onclick={handleApply}>
				{exporting ? 'Memproses...' : 'Terapkan Banner'}
			</Button>
		</div>
	</div>
</div>
