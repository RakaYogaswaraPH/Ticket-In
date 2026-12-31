import { clsx, type ClassValue } from 'clsx';
import { twMerge } from 'tailwind-merge';
import { i18n } from '#lib/stores/i18n.svelte.js';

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
 * into localized labels without numeric prefixes.
 */
export function formatPriorityLabel(name?: string | null): string {
	const clean = (name ?? '').replace(/^\d+\s*/, '').trim().toLowerCase();
	const isId = i18n.locale === 'id';
	if (clean === 'low') return isId ? 'Rendah' : 'Low';
	if (clean === 'normal') return isId ? 'Sedang' : 'Medium';
	if (clean === 'high') return isId ? 'Tinggi' : 'High';
	return clean ? clean.charAt(0).toUpperCase() + clean.slice(1) : isId ? 'Sedang' : 'Medium';
}

/**
 * Format Zammad ticket state names into localized labels (id / en).
 */
export function formatStateLabel(name?: string | null): string {
	const clean = (name ?? '').trim().toLowerCase();
	const isId = i18n.locale === 'id';
	if (clean === 'new') return isId ? 'Baru' : 'New';
	if (clean === 'open') return isId ? 'Terbuka' : 'Open';
	if (clean === 'pending reminder') return isId ? 'Menunggu Pengingat' : 'Pending Reminder';
	if (clean === 'pending close') return isId ? 'Menunggu Tutup' : 'Pending Close';
	if (clean === 'pending') return isId ? 'Menunggu' : 'Pending';
	if (clean === 'closed') return isId ? 'Ditutup' : 'Closed';
	if (clean === 'merged') return isId ? 'Digabung' : 'Merged';
	if (clean === 'removed') return isId ? 'Dihapus' : 'Removed';
	return clean ? clean.charAt(0).toUpperCase() + clean.slice(1) : isId ? 'Terbuka' : 'Open';
}
