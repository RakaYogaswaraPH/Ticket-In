<script lang="ts">
	import type { TransitionConfig } from 'svelte/transition';
	import { flip } from 'svelte/animate';
	import { cubicIn, cubicOut } from 'svelte/easing';
	import { toast } from '#lib/stores/toast.svelte.js';
	import { CheckCircle2, AlertCircle, X } from '@lucide/svelte';

	function toastIn(
		_node: Element,
		{ duration = 420 }: { duration?: number } = {}
	): TransitionConfig {
		return {
			duration,
			easing: cubicOut,
			css: (t, u) =>
				`opacity: ${Math.min(1, t * 1.15).toFixed(3)}; transform: translate3d(${(u * 40).toFixed(1)}px, ${(u * -8).toFixed(1)}px, 0) scale(${(0.92 + t * 0.08).toFixed(4)});`
		};
	}

	function toastOut(
		_node: Element,
		{ duration = 320 }: { duration?: number } = {}
	): TransitionConfig {
		return {
			duration,
			easing: cubicIn,
			css: (t, u) =>
				`opacity: ${t.toFixed(3)}; transform: translate3d(${(u * 44).toFixed(1)}px, ${(u * -4).toFixed(1)}px, 0) scale(${(0.94 + t * 0.06).toFixed(4)});`
		};
	}
</script>

<div
	aria-live="polite"
	class="pointer-events-none fixed top-20 right-4 z-[60] flex w-auto max-w-[calc(100vw-2rem)] flex-col items-end gap-2.5 sm:right-6"
>
	{#each toast.items as item (item.id)}
		<div
			role="status"
			animate:flip={{ duration: 260, easing: cubicOut }}
			in:toastIn|global
			out:toastOut|global
			class="pointer-events-auto relative flex max-w-sm items-center gap-2.5 overflow-hidden rounded-xl border px-3.5 py-2.5 text-xs font-medium shadow-lg backdrop-blur-md {item.variant ===
			'success'
				? 'border-emerald-500/35 bg-emerald-50/95 text-emerald-900 shadow-emerald-950/10 dark:bg-emerald-950/92 dark:text-emerald-100'
				: 'border-destructive/35 bg-card/95 text-destructive shadow-black/15'}"
		>
			{#if item.variant === 'success'}
				<CheckCircle2 class="size-4 shrink-0 text-emerald-600 dark:text-emerald-400" />
			{:else}
				<AlertCircle class="size-4 shrink-0 text-destructive" />
			{/if}
			<span class="leading-snug">{item.message}</span>
			<button
				type="button"
				onclick={() => toast.dismiss(item.id)}
				aria-label="Tutup notifikasi"
				class="ml-1 shrink-0 rounded-md p-0.5 opacity-70 transition-opacity hover:bg-black/5 hover:opacity-100 dark:hover:bg-white/10"
			>
				<X class="size-3.5" />
			</button>
			<div
				class="pointer-events-none absolute right-0 bottom-0 left-0 h-[2px] origin-left {item.variant ===
				'success'
					? 'bg-emerald-500/70'
					: 'bg-destructive/70'}"
				style="animation: toast-progress {item.durationMs}ms linear forwards;"
			></div>
		</div>
	{/each}
</div>

<style>
	@keyframes toast-progress {
		from {
			transform: scaleX(1);
		}
		to {
			transform: scaleX(0);
		}
	}
</style>
