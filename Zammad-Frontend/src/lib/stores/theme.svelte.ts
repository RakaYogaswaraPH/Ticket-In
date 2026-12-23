export type ColorMode = 'light' | 'dark';

export const COLOR_MODE_STORAGE_KEY = 'brisk_color_mode';

type ViewTransitionLike = {
	ready: Promise<void>;
	finished: Promise<void>;
};

type DocumentWithViewTransition = Document & {
	startViewTransition?: (updateCallback: () => void | Promise<void>) => ViewTransitionLike;
};

class ThemeModeStore {
	mode = $state<ColorMode>('light');
	private applyCallback: (() => void) | null = null;
	private transitionTimer: ReturnType<typeof setTimeout> | null = null;

	isDark = $derived(this.mode === 'dark');

	constructor() {
		if (typeof window !== 'undefined') {
			const saved = localStorage.getItem(COLOR_MODE_STORAGE_KEY);
			if (saved === 'dark' || saved === 'light') {
				this.mode = saved;
			} else if (window.matchMedia?.('(prefers-color-scheme: dark)').matches) {
				this.mode = 'dark';
			}
			this.syncDomClass(this.mode);
		}
	}

	registerApplyHook(cb: () => void): void {
		this.applyCallback = cb;
	}

	private syncDomClass(next: ColorMode): void {
		if (typeof document === 'undefined') return;
		const root = document.documentElement;
		root.classList.toggle('dark', next === 'dark');
		root.dataset.colorMode = next;
		root.style.colorScheme = next;
	}

	private commitMode(next: ColorMode): void {
		this.mode = next;
		if (typeof localStorage !== 'undefined') {
			try {
				localStorage.setItem(COLOR_MODE_STORAGE_KEY, next);
			} catch {
				// Ignore storage errors
			}
		}
		this.syncDomClass(next);
		this.applyCallback?.();
	}

	toggle(originEvent?: MouseEvent): void {
		const next: ColorMode = this.mode === 'dark' ? 'light' : 'dark';
		this.setMode(next, originEvent);
	}

	setMode(next: ColorMode, originEvent?: MouseEvent): void {
		if (next === this.mode && typeof document !== 'undefined') {
			return;
		}

		if (typeof document === 'undefined' || typeof window === 'undefined') {
			this.commitMode(next);
			return;
		}

		const root = document.documentElement;
		const doc = document as DocumentWithViewTransition;
		const prefersReducedMotion = window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;

		// Circular reveal via View Transitions API when supported and origin click coordinates exist
		if (!prefersReducedMotion && typeof doc.startViewTransition === 'function' && originEvent) {
			const x = originEvent.clientX || window.innerWidth - 56;
			const y = originEvent.clientY || 32;
			const endRadius = Math.hypot(
				Math.max(x, window.innerWidth - x),
				Math.max(y, window.innerHeight - y)
			);

			root.classList.add('theme-view-transition');
			const transition = doc.startViewTransition(() => {
				this.commitMode(next);
			});

			transition.ready
				.then(() => {
					root.animate(
						{
							clipPath: [
								`circle(0px at ${x}px ${y}px)`,
								`circle(${Math.ceil(endRadius)}px at ${x}px ${y}px)`
							]
						},
						{
							duration: 460,
							easing: 'cubic-bezier(0.22, 1, 0.36, 1)',
							pseudoElement: '::view-transition-new(root)'
						}
					);
				})
				.catch(() => {
					// Fallback silently if view transition is interrupted
				});

			transition.finished.finally(() => {
				root.classList.remove('theme-view-transition');
			});
			return;
		}

		// Smooth synchronized CSS color interpolation fallback
		if (!prefersReducedMotion) {
			root.classList.add('theme-color-transition');
			if (this.transitionTimer) clearTimeout(this.transitionTimer);
			this.transitionTimer = setTimeout(() => {
				root.classList.remove('theme-color-transition');
				this.transitionTimer = null;
			}, 420);
		}

		this.commitMode(next);
	}
}

export const theme = new ThemeModeStore();
