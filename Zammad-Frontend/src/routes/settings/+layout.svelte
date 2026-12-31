<script lang="ts">
	import { page } from '$app/state';
	import { fly } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';
	import type { Snippet } from 'svelte';
	import { auth } from '#lib/stores/auth.svelte.js';
	import { i18n } from '#lib/stores/i18n.svelte.js';
	import { settingsCategories } from '#lib/config/settings-menu.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { ShieldAlert, Settings } from '@lucide/svelte';

	interface Props {
		children: Snippet;
	}

	let { children }: Props = $props();
</script>

{#if !auth.isAdmin}
	<Card.Root class="mx-auto max-w-lg">
		<Card.Header>
			<Card.Title class="flex items-center gap-2 text-destructive">
				<ShieldAlert class="size-5" />
				<span>{i18n.t('settings.restricted.title')}</span>
			</Card.Title>
			<Card.Description>
				{i18n.t('settings.restricted.desc')}
			</Card.Description>
		</Card.Header>
	</Card.Root>
{:else}
	<div class="flex flex-col gap-5 @4xl:flex-row">
		<!-- Complete Zammad Settings Sub-Navigation (Outer rounded shell clips scrollbar cleanly) -->
		<aside class="w-full shrink-0 @4xl:w-58">
			<div
				class="overflow-hidden rounded-xl border bg-card text-card-foreground shadow-2xs ring-1 ring-foreground/5 @4xl:sticky @4xl:top-20"
			>
				<div
					class="settings-nav-scroll max-h-56 overflow-y-auto p-2.5 @4xl:max-h-[calc(100vh-7rem)]"
				>
					{#each settingsCategories as cat, idx (cat.title)}
						<div class={idx > 0 ? 'mt-3 border-t pt-2.5' : ''}>
							<div
								class="flex items-center gap-1.5 px-2.5 py-1 text-[11px] font-bold tracking-wider text-muted-foreground uppercase"
							>
								{#if idx === 0}
									<Settings class="size-3.5 text-primary" />
								{/if}
								<span>{i18n.raw(`settings.cat.${cat.title}`, cat.title)}</span>
							</div>
							<nav class="mt-1.5 grid grid-cols-2 gap-1.5 @md:grid-cols-3 @2xl:grid-cols-4 @4xl:grid-cols-1">
								{#each cat.items as sec (sec.href)}
									<a
										href={sec.href}
										class="rounded-md px-2.5 py-1.5 text-[13px] font-medium transition-colors {page.url
											.pathname === sec.href
											? 'bg-primary text-primary-foreground shadow-xs'
											: 'text-muted-foreground hover:bg-muted hover:text-foreground'}"
									>
										{i18n.raw(`settings.item.${sec.slug}`, sec.label)}
									</a>
								{/each}
							</nav>
						</div>
					{/each}
				</div>
			</div>
		</aside>

		<!-- Settings Content (own @container so sub-pages adapt to actual remaining pane width) -->
		<div class="@container min-w-0 flex-1">
			{#key page.url.pathname}
				<div in:fly={{ y: 6, duration: 180, easing: cubicOut }}>
					{@render children()}
				</div>
			{/key}
		</div>
	</div>
{/if}
