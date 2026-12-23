import { clsx, type ClassValue } from 'clsx';
import { twMerge } from 'tailwind-merge';

/**
 * Merge Tailwind CSS class names with clsx and tailwind-merge.
 */
export function cn(...inputs: ClassValue[]) {
	return twMerge(clsx(inputs));
}

export type WithoutChild<T> = T extends { child?: unknown } ? Omit<T, 'child'> : T;
export type WithoutChildren<T> = T extends { children?: unknown } ? Omit<T, 'children'> : T;
export type WithoutChildrenOrChild<T> = WithoutChildren<WithoutChild<T>>;
export type WithElementRef<T, U extends HTMLElement = HTMLElement> = T & { ref?: U | null };

/**
 * Format Zammad priority names (e.g. "1 low", "2 normal", "3 high")
 * into clean Indonesian labels without numeric prefixes.
 */
export function formatPriorityLabel(name?: string | null): string {
	const clean = (name ?? '').replace(/^\d+\s*/, '').trim().toLowerCase();
	if (clean === 'low') return 'Rendah';
	if (clean === 'normal') return 'Normal';
	if (clean === 'high') return 'Mendesak';
	return clean ? clean.charAt(0).toUpperCase() + clean.slice(1) : 'Normal';
}
