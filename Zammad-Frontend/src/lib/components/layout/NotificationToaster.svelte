<script lang="ts">
	import { goto } from '$app/navigation';
	import { fly } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import { notifications } from '#lib/stores/notifications.svelte.js';
	import { Ticket, MessageSquare, CheckCircle2, X } from '@lucide/svelte';

	async function openTicket(id: number, toastId: string) {
		notifications.dismiss(toastId);
		await goto(`/tickets/${id}`);
	}
</script>

{#if notifications.toasts.length > 0}
	<div
		aria-live="polite"
		class="fixed bottom-[calc(1rem+env(safe-area-inset-bottom))] left-4 z-50 flex w-80 max-w-[calc(100vw-2rem)] flex-col gap-2"
	>
		{#each notifications.toasts as toast (toast.id)}
			<div
				in:fly={{ x: -24, y: 12, duration: 240, easing: cubicOut }}
				out:fly={{ x: -24, duration: 180 }}
				class="group relative flex items-start gap-3 rounded-xl border bg-card p-3.5 shadow-lg shadow-black/10 transition-colors hover:border-primary/40"
			>
				<button
					type="button"
					onclick={() => openTicket(toast.ticketId, toast.id)}
					class="flex min-w-0 flex-1 items-start gap-3 text-left"
				>
					<div
						class="mt-0.5 flex size-8 shrink-0 items-center justify-center rounded-lg {toast.variant ===
						'closed'
							? 'bg-emerald-500/15 text-emerald-600'
							: 'bg-primary/15 text-primary'}"
					>
						{#if toast.variant === 'closed'}
							<CheckCircle2 class="size-4" />
						{:else if toast.variant === 'reply'}
							<MessageSquare class="size-4" />
						{:else}
							<Ticket class="size-4" />
						{/if}
					</div>

					<div class="min-w-0 flex-1">
						<p class="text-xs font-bold text-foreground">{toast.title}</p>
						<p class="mt-0.5 line-clamp-2 text-xs text-muted-foreground">{toast.message}</p>
					</div>
				</button>

				<button
					type="button"
					onclick={() => notifications.dismiss(toast.id)}
					aria-label="Tutup notifikasi"
					class="shrink-0 rounded-md p-1 text-muted-foreground hover:bg-muted hover:text-foreground"
				>
					<X class="size-3.5" />
				</button>
			</div>
		{/each}
	</div>
{/if}
