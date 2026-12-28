export interface ToastItem {
	id: string;
	message: string;
	variant: 'success' | 'error';
	durationMs: number;
}

class ToastStore {
	items = $state<ToastItem[]>([]);
	private timers = new Map<string, ReturnType<typeof setTimeout>>();

	private push(message: string, variant: 'success' | 'error', durationMs = 3400): void {
		const trimmed = message.trim();
		if (!trimmed) return;

		const id = `toast-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`;
		// Keep at most 3 stacked toasts
		if (this.items.length >= 3) {
			const oldest = this.items[0];
			this.dismiss(oldest.id);
		}
		this.items = [...this.items, { id, message: trimmed, variant, durationMs }];

		const timer = setTimeout(() => {
			this.dismiss(id);
		}, durationMs);
		this.timers.set(id, timer);
	}

	success(message: string, durationMs = 3400): void {
		this.push(message, 'success', durationMs);
	}

	error(message: string, durationMs = 4500): void {
		this.push(message, 'error', durationMs);
	}

	dismiss(id: string): void {
		const timer = this.timers.get(id);
		if (timer) {
			clearTimeout(timer);
			this.timers.delete(id);
		}
		this.items = this.items.filter((item) => item.id !== id);
	}
}

export const toast = new ToastStore();
