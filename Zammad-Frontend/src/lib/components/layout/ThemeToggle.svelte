<script lang="ts">
	import { theme } from '#lib/stores/theme.svelte.js';
	import { Sun, Moon } from '@lucide/svelte';

	interface Props {
		compact?: boolean;
	}

	let { compact = false }: Props = $props();
</script>

<button
	type="button"
	onclick={(e) => theme.toggle(e)}
	title={theme.isDark ? 'Ubah ke Light Theme' : 'Ubah ke Dark Theme'}
	aria-label={theme.isDark ? 'Ubah ke Light Theme' : 'Ubah ke Dark Theme'}
	aria-pressed={theme.isDark}
	class="group relative inline-flex shrink-0 items-center justify-center overflow-hidden rounded-lg text-muted-foreground transition-colors duration-200 hover:bg-muted hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring/50 focus-visible:outline-none {compact
		? 'min-h-11 min-w-11 lg:size-7.5 lg:min-h-7.5 lg:min-w-7.5'
		: 'min-h-11 min-w-11 lg:size-8 lg:min-h-8 lg:min-w-8'}"
>
	<!-- Sun Icon (Active in Light Mode) -->
	<span
		class="absolute inset-0 flex items-center justify-center transition-all duration-400 ease-[cubic-bezier(0.22,1,0.36,1)] {theme.isDark
			? 'scale-0 -rotate-90 opacity-0'
			: 'scale-100 rotate-0 opacity-100'}"
	>
		<Sun class="size-4 text-amber-500 transition-transform duration-300 group-hover:rotate-12" />
	</span>

	<!-- Moon Icon (Active in Dark Mode) -->
	<span
		class="absolute inset-0 flex items-center justify-center transition-all duration-400 ease-[cubic-bezier(0.22,1,0.36,1)] {theme.isDark
			? 'scale-100 rotate-0 opacity-100'
			: 'scale-0 rotate-90 opacity-0'}"
	>
		<Moon class="size-4 text-primary transition-transform duration-300 group-hover:-rotate-12" />
	</span>
</button>
