<script lang="ts">
	interface Props {
		dark?: boolean;
	}

	let { dark = false }: Props = $props();
</script>

<a
	href="https://zammad.org"
	target="_blank"
	rel="noopener noreferrer"
	class="fixed right-3 bottom-3 z-30 inline-flex min-h-11 items-center gap-1.5 rounded-full border px-3 py-1 text-[11px] font-medium shadow-xs backdrop-blur-sm transition-all duration-200 lg:min-h-0 lg:px-2.5 {dark
		? 'border-white/10 bg-[#1A1A1F]/85 text-zinc-400 opacity-85 hover:border-primary/45 hover:text-zinc-200 hover:opacity-100'
		: 'border-border/70 bg-background/80 text-muted-foreground opacity-75 hover:border-primary/40 hover:text-foreground hover:opacity-100'}"
	title="Powered by Zammad"
>
	<!-- Compact Zammad Emblem SVG -->
	<svg
		viewBox="0 0 24 24"
		fill="none"
		xmlns="http://www.w3.org/2000/svg"
		class="size-3.5 shrink-0"
		aria-hidden="true"
	>
		<path d="M4 5L12 12L4 19V5Z" fill="#FF3E00" />
		<path d="M12 12L20 5V19L12 12Z" fill="#F59E0B" />
		<path d="M8 15L12 12L16 15L12 20L8 15Z" fill={dark ? '#FAF9F6' : '#18181B'} />
	</svg>
	<span>
		Powered by
		<strong class="font-semibold {dark ? 'text-zinc-200' : 'text-foreground'}">Zammad</strong>
	</span>
</a>
