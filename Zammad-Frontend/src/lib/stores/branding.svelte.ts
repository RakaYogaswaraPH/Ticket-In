import { api } from '#lib/api/client.js';
import { theme, type ColorMode } from '#lib/stores/theme.svelte.js';
import { i18n } from '#lib/stores/i18n.svelte.js';

export type LogoMode = 'icon' | 'image';
export type LogoIconKey =
	| 'zap'
	| 'headset'
	| 'shield'
	| 'lifebuoy'
	| 'terminal'
	| 'building'
	| 'layers'
	| 'globe'
	| 'sparkles'
	| 'message';
export type LogoShape = 'rounded' | 'circle' | 'hexagon' | 'plain';
export type SurfaceTheme = 'warm' | 'clean' | 'tinted' | 'slate';
export type SidebarStyle = 'match' | 'white' | 'dark';
export type RadiusPreset = 'sharp' | 'balanced' | 'rounded';
export type FontPreset = 'system' | 'geometric' | 'humanist' | 'mono_accent';
export type LoginTheme = 'dark' | 'light';
export type LoginPattern = 'honeycomb' | 'grid' | 'dots' | 'aurora';
export type PreloaderStyle = 'honeycomb' | 'orbital' | 'pulse_grid' | 'wave_bars' | 'minimal';
export type PreloaderTheme = 'dark' | 'light' | 'brand';
export type PreloaderDuration = 'fast' | 'normal' | 'dramatic';

export interface BrandingConfig {
	app_name: string;
	app_subtitle: string;
	header_title: string;
	organization: string;
	logo_mode: LogoMode;
	logo_icon: LogoIconKey;
	logo_shape: LogoShape;
	logo_data_url: string;
	favicon_data_url: string;
	accent_color: string;
	surface_theme: SurfaceTheme;
	sidebar_style: SidebarStyle;
	radius_preset: RadiusPreset;
	font_preset: FontPreset;
	login_theme: LoginTheme;
	login_pattern: LoginPattern;
	login_heading: string;
	login_subheading: string;
	footer_text: string;
	show_preloader: boolean;
	preloader_style: PreloaderStyle;
	preloader_theme: PreloaderTheme;
	preloader_duration: PreloaderDuration;
	preloader_text: string;
	show_powered_by: boolean;
}

export interface BrandingApiPayload {
	branding: Partial<BrandingConfig>;
	system?: {
		product_name?: string;
		organization?: string;
		locale_default?: string;
		timezone_default?: string;
	};
}

export const DEFAULT_BRANDING: BrandingConfig = {
	app_name: 'Brisk',
	app_subtitle: 'IT Helpdesk',
	header_title: 'Brisk — Portal Layanan IT Helpdesk',
	organization: '',
	logo_mode: 'icon',
	logo_icon: 'zap',
	logo_shape: 'rounded',
	logo_data_url: '',
	favicon_data_url: '',
	accent_color: '#FF3E00',
	surface_theme: 'warm',
	sidebar_style: 'match',
	radius_preset: 'balanced',
	font_preset: 'system',
	login_theme: 'dark',
	login_pattern: 'honeycomb',
	login_heading: 'Masuk',
	login_subheading: 'Masukkan akun Anda untuk mengakses portal.',
	footer_text: '',
	show_preloader: true,
	preloader_style: 'honeycomb',
	preloader_theme: 'dark',
	preloader_duration: 'normal',
	preloader_text: 'Memuat portal...',
	show_powered_by: true
};

export interface AccentPreset {
	id: string;
	name: string;
	hex: string;
	note: string;
}

export const ACCENT_PRESETS: AccentPreset[] = [
	{ id: 'vermilion', name: 'Vermilion Flame', hex: '#FF3E00', note: 'Bawaan Brisk' },
	{ id: 'ocean', name: 'Ocean Blue', hex: '#2563EB', note: 'Korporat & Instansi' },
	{ id: 'emerald', name: 'Emerald Teal', hex: '#059669', note: 'Layanan Publik' },
	{ id: 'indigo', name: 'Royal Indigo', hex: '#4F46E5', note: 'Enterprise SaaS' },
	{ id: 'violet', name: 'Violet Iris', hex: '#7C3AED', note: 'Modern Tech' },
	{ id: 'crimson', name: 'Crimson Rose', hex: '#E11D48', note: 'Tanggap Cepat' },
	{ id: 'amber', name: 'Amber Ochre', hex: '#D97706', note: 'Energi & Operasional' },
	{ id: 'sky', name: 'Cerulean Sky', hex: '#0284C7', note: 'Cloud & Jaringan' },
	{ id: 'teal', name: 'Deep Petrol', hex: '#0F766E', note: 'Finansial' },
	{ id: 'obsidian', name: 'Obsidian Mono', hex: '#27272A', note: 'Minimalis Monokrom' }
];

export interface LogoIconPreset {
	id: LogoIconKey;
	label: string;
	svgBody: string;
}

export const LOGO_ICON_PRESETS: LogoIconPreset[] = [
	{
		id: 'zap',
		label: 'Swift Bolt',
		svgBody:
			'<path d="M13.5 2.5L5.5 13H11.5L10.5 21.5L18.5 11H12.5L13.5 2.5Z" fill="currentColor" stroke="currentColor" stroke-width="1.2" stroke-linejoin="round"/>'
	},
	{
		id: 'headset',
		label: 'Helpdesk',
		svgBody:
			'<path d="M4 13v-1a8 8 0 0 1 16 0v1" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><rect x="3" y="12" width="4" height="6" rx="1.8" fill="currentColor"/><rect x="17" y="12" width="4" height="6" rx="1.8" fill="currentColor"/><path d="M19 18v1a2 2 0 0 1-2 2h-4" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>'
	},
	{
		id: 'shield',
		label: 'Cyber Shield',
		svgBody:
			'<path d="M12 2.8L4.5 6v5.6c0 5 3.2 9.4 7.5 10.6 4.3-1.2 7.5-5.6 7.5-10.6V6L12 2.8Z" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/><path d="M9 12.2l2 2 4-4.2" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'
	},
	{
		id: 'lifebuoy',
		label: 'Support Buoy',
		svgBody:
			'<circle cx="12" cy="12" r="9" stroke="currentColor" stroke-width="2"/><circle cx="12" cy="12" r="4" stroke="currentColor" stroke-width="2"/><path d="M5.6 5.6l3.5 3.5M14.9 14.9l3.5 3.5M18.4 5.6l-3.5 3.5M9.1 14.9l-3.5 3.5" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>'
	},
	{
		id: 'terminal',
		label: 'IT Ops',
		svgBody:
			'<rect x="3" y="4" width="18" height="16" rx="3" stroke="currentColor" stroke-width="2"/><path d="M7.5 9.5L10.5 12l-3 2.5M12.5 14.5h4" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'
	},
	{
		id: 'building',
		label: 'Instansi',
		svgBody:
			'<path d="M4 21h16M6 21V5a1.5 1.5 0 0 1 1.5-1.5h9A1.5 1.5 0 0 1 18 5v16" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><path d="M9.5 8h1.5M13 8h1.5M9.5 12h1.5M13 12h1.5M10.5 21v-4h3v4" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'
	},
	{
		id: 'layers',
		label: 'Service Hub',
		svgBody:
			'<path d="M12 3.5L3.5 8 12 12.5 20.5 8 12 3.5Z" fill="currentColor"/><path d="M3.5 12.5L12 17l8.5-4.5M3.5 16.5L12 21l8.5-4.5" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'
	},
	{
		id: 'globe',
		label: 'Network',
		svgBody:
			'<circle cx="12" cy="12" r="9" stroke="currentColor" stroke-width="2"/><path d="M3.5 12h17M12 3a13.5 13.5 0 0 1 3.6 9A13.5 13.5 0 0 1 12 21a13.5 13.5 0 0 1-3.6-9A13.5 13.5 0 0 1 12 3Z" stroke="currentColor" stroke-width="1.8"/>'
	},
	{
		id: 'sparkles',
		label: 'Smart Desk',
		svgBody:
			'<path d="M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9L12 3Z" fill="currentColor"/><path d="M18.5 16l.8 2.2 2.2.8-2.2.8-.8 2.2-.8-2.2-2.2-.8 2.2-.8.8-2.2Z" fill="currentColor"/>'
	},
	{
		id: 'message',
		label: 'Care Desk',
		svgBody:
			'<path d="M5 5.5h14A2.5 2.5 0 0 1 21.5 8v7a2.5 2.5 0 0 1-2.5 2.5H9.5L4.5 21v-3.5A2.5 2.5 0 0 1 2.5 15V8A2.5 2.5 0 0 1 5 5.5Z" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/><circle cx="8.5" cy="11.5" r="1.2" fill="currentColor"/><circle cx="12" cy="11.5" r="1.2" fill="currentColor"/><circle cx="15.5" cy="11.5" r="1.2" fill="currentColor"/>'
	}
];

const CACHE_KEY = 'brisk_branding_cache_v1';

function parseHexRgb(hex: string): [number, number, number] {
	const clean = /^#[0-9a-fA-F]{6}$/.test(hex) ? hex.slice(1) : 'FF3E00';
	return [
		parseInt(clean.slice(0, 2), 16),
		parseInt(clean.slice(2, 4), 16),
		parseInt(clean.slice(4, 6), 16)
	];
}

function rgbToHex(r: number, g: number, b: number): string {
	const clamp = (n: number) => Math.max(0, Math.min(255, Math.round(n)));
	return (
		'#' +
		[clamp(r), clamp(g), clamp(b)]
			.map((v) => v.toString(16).padStart(2, '0'))
			.join('')
			.toUpperCase()
	);
}

function mixHex(hexA: string, hexB: string, weightA: number): string {
	const [r1, g1, b1] = parseHexRgb(hexA);
	const [r2, g2, b2] = parseHexRgb(hexB);
	const w = Math.max(0, Math.min(1, weightA));
	return rgbToHex(r1 * w + r2 * (1 - w), g1 * w + g2 * (1 - w), b1 * w + b2 * (1 - w));
}

function shiftHueHex(hex: string, degreeShift: number, lightnessBoost = 0): string {
	const [rRaw, gRaw, bRaw] = parseHexRgb(hex);
	const r = rRaw / 255;
	const g = gRaw / 255;
	const b = bRaw / 255;
	const max = Math.max(r, g, b);
	const min = Math.min(r, g, b);
	let h = 0;
	let s = 0;
	let l = (max + min) / 2;

	if (max !== min) {
		const d = max - min;
		s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
		switch (max) {
			case r:
				h = (g - b) / d + (g < b ? 6 : 0);
				break;
			case g:
				h = (b - r) / d + 2;
				break;
			default:
				h = (r - g) / d + 4;
				break;
		}
		h /= 6;
	}

	// If nearly achromatic (e.g. Obsidian Mono), create subtle cool slate highlights
	if (s < 0.08) {
		return lightnessBoost >= 0 ? mixHex(hex, '#71717A', 0.45) : mixHex(hex, '#3F3F46', 0.6);
	}

	h = (h * 360 + degreeShift + 360) % 360;
	l = Math.max(0.28, Math.min(0.72, l + lightnessBoost));
	const sat = Math.max(0.55, Math.min(0.95, s * 1.05));

	const c = (1 - Math.abs(2 * l - 1)) * sat;
	const x = c * (1 - Math.abs(((h / 60) % 2) - 1));
	const m = l - c / 2;
	let r1 = 0,
		g1 = 0,
		b1 = 0;
	if (h < 60) [r1, g1, b1] = [c, x, 0];
	else if (h < 120) [r1, g1, b1] = [x, c, 0];
	else if (h < 180) [r1, g1, b1] = [0, c, x];
	else if (h < 240) [r1, g1, b1] = [0, x, c];
	else if (h < 300) [r1, g1, b1] = [x, 0, c];
	else [r1, g1, b1] = [c, 0, x];

	return rgbToHex((r1 + m) * 255, (g1 + m) * 255, (b1 + m) * 255);
}

function pickReadableForeground(hex: string): string {
	const [r, g, b] = parseHexRgb(hex).map((v) => {
		const s = v / 255;
		return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
	});
	const luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b;
	return luminance > 0.44 ? '#18181B' : '#FFFFFF';
}

function sanitizeBranding(raw: Partial<BrandingConfig> | null | undefined): BrandingConfig {
	const src = raw && typeof raw === 'object' ? raw : {};
	const merged: BrandingConfig = {
		...DEFAULT_BRANDING,
		...src
	};

	merged.app_name = String(merged.app_name ?? '').trim() || DEFAULT_BRANDING.app_name;
	merged.app_subtitle = String(merged.app_subtitle ?? '').trim();
	merged.header_title = String(merged.header_title ?? '').trim();
	merged.organization = String(merged.organization ?? '').trim();
	merged.login_heading = String(merged.login_heading ?? '').trim() || DEFAULT_BRANDING.login_heading;
	merged.login_subheading = String(merged.login_subheading ?? '').trim();
	merged.footer_text = String(merged.footer_text ?? '').trim();
	merged.preloader_text =
		String(merged.preloader_text ?? '').trim() || DEFAULT_BRANDING.preloader_text;

	const hex = String(merged.accent_color ?? '').trim().toUpperCase();
	merged.accent_color = /^#[0-9A-F]{6}$/.test(hex) ? hex : DEFAULT_BRANDING.accent_color;

	if (merged.logo_mode === 'image' && !merged.logo_data_url) {
		merged.logo_mode = 'icon';
	}

	return merged;
}

export function getLogoIconSvg(icon: LogoIconKey): string {
	return (
		LOGO_ICON_PRESETS.find((item) => item.id === icon)?.svgBody ?? LOGO_ICON_PRESETS[0].svgBody
	);
}

export function applyThemeToDocument(
	cfg: BrandingConfig,
	modeOverride?: ColorMode
): void {
	if (typeof document === 'undefined') return;

	const root = document.documentElement;
	const isDark =
		modeOverride !== undefined
			? modeOverride === 'dark'
			: theme.mode === 'dark' || root.classList.contains('dark');

	root.classList.toggle('dark', isDark);
	root.dataset.colorMode = isDark ? 'dark' : 'light';
	root.style.colorScheme = isDark ? 'dark' : 'light';

	let primary = cfg.accent_color;
	// If accent is very dark (e.g. Obsidian Mono #27272A) while in dark mode, lift it so buttons & active states stay crisp
	const [pr, pg, pb] = parseHexRgb(primary);
	const roughLuma = (0.299 * pr + 0.587 * pg + 0.114 * pb) / 255;
	if (isDark && roughLuma < 0.24) {
		primary = mixHex(primary, '#F4F4F5', 0.22);
	}

	const primaryFg = pickReadableForeground(primary);
	const brandHover = isDark ? mixHex(primary, '#FFFFFF', 0.88) : mixHex(primary, '#000000', 0.86);
	const brandGlow = mixHex(primary, '#FFFFFF', 0.74);
	const brandSecondary = shiftHueHex(primary, 34, 0.04);
	const brandTertiary = shiftHueHex(primary, -30, 0.02);
	const brandDeepBg = mixHex(primary, '#0E0E13', 0.22);
	const softTint = isDark ? mixHex(primary, '#18181F', 0.18) : mixHex(primary, '#FFFFFF', 0.09);
	const deepAccentText = isDark ? mixHex(primary, '#FFFFFF', 0.58) : mixHex(primary, '#09090B', 0.76);

	root.style.setProperty('--primary', primary);
	root.style.setProperty('--primary-foreground', primaryFg);
	root.style.setProperty('--ring', primary);
	root.style.setProperty('--chart-1', primary);
	root.style.setProperty('--brand-hover', brandHover);
	root.style.setProperty('--brand-glow', brandGlow);
	root.style.setProperty('--brand-secondary', brandSecondary);
	root.style.setProperty('--brand-tertiary', brandTertiary);
	root.style.setProperty('--brand-deep-bg', brandDeepBg);
	root.style.setProperty('--accent', softTint);
	root.style.setProperty('--accent-foreground', deepAccentText);

	if (isDark) {
		let surfaceBg = '#101013';
		let cardBg = '#17171C';
		let secondaryBg = '#1F1F26';
		let mutedBg = '#1E1E25';
		let borderCol = '#2A2A33';

		if (cfg.surface_theme === 'clean') {
			surfaceBg = '#0C1017';
			cardBg = '#131923';
			secondaryBg = '#1B2330';
			mutedBg = '#19212E';
			borderCol = '#253041';
		} else if (cfg.surface_theme === 'tinted') {
			surfaceBg = mixHex(primary, '#0E0E13', 0.05);
			cardBg = mixHex(primary, '#16161D', 0.075);
			secondaryBg = mixHex(primary, '#1F1F28', 0.11);
			mutedBg = mixHex(primary, '#1E1E27', 0.1);
			borderCol = mixHex(primary, '#2B2B36', 0.16);
		} else if (cfg.surface_theme === 'slate') {
			surfaceBg = '#121316';
			cardBg = '#191A1F';
			secondaryBg = '#22242B';
			mutedBg = '#202229';
			borderCol = '#2D3039';
		}

		root.style.setProperty('--background', surfaceBg);
		root.style.setProperty('--foreground', '#F4F4F5');
		root.style.setProperty('--card', cardBg);
		root.style.setProperty('--card-foreground', '#F4F4F5');
		root.style.setProperty('--popover', cardBg);
		root.style.setProperty('--popover-foreground', '#F4F4F5');
		root.style.setProperty('--secondary', secondaryBg);
		root.style.setProperty('--secondary-foreground', '#F4F4F5');
		root.style.setProperty('--muted', mutedBg);
		root.style.setProperty('--muted-foreground', '#A1A1AA');
		root.style.setProperty('--destructive', '#EF4444');
		root.style.setProperty('--border', borderCol);
		root.style.setProperty('--input', borderCol);

		// Dark Mode Sidebar
		const darkSidebarBg =
			cfg.sidebar_style === 'white'
				? cardBg
				: cfg.sidebar_style === 'dark'
					? '#0B0B0E'
					: mixHex(surfaceBg, '#0A0A0D', 0.55);

		root.style.setProperty('--sidebar-primary', primary);
		root.style.setProperty('--sidebar-primary-foreground', primaryFg);
		root.style.setProperty('--sidebar-ring', primary);
		root.style.setProperty('--sidebar', darkSidebarBg);
		root.style.setProperty('--sidebar-foreground', '#F4F4F5');
		root.style.setProperty('--sidebar-border', borderCol);
		root.style.setProperty('--sidebar-accent', softTint);
		root.style.setProperty('--sidebar-accent-foreground', '#FFFFFF');
	} else {
		// Light Surface Theme
		let surfaceBg = '#FAF9F6';
		let secondaryBg = '#F4F1EA';
		let mutedBg = '#F4F1EA';
		let borderCol = '#E8E4DC';

		if (cfg.surface_theme === 'clean') {
			surfaceBg = '#F8FAFC';
			secondaryBg = '#F1F5F9';
			mutedBg = '#F1F5F9';
			borderCol = '#E2E8F0';
		} else if (cfg.surface_theme === 'tinted') {
			surfaceBg = mixHex(primary, '#FFFFFF', 0.035);
			secondaryBg = mixHex(primary, '#F8FAFC', 0.075);
			mutedBg = mixHex(primary, '#F8FAFC', 0.075);
			borderCol = mixHex(primary, '#E4E4E7', 0.14);
		} else if (cfg.surface_theme === 'slate') {
			surfaceBg = '#F4F4F5';
			secondaryBg = '#E7E7EB';
			mutedBg = '#ECECEF';
			borderCol = '#DCDCE2';
		}

		root.style.setProperty('--background', surfaceBg);
		root.style.setProperty('--foreground', '#18181B');
		root.style.setProperty('--card', '#FFFFFF');
		root.style.setProperty('--card-foreground', '#18181B');
		root.style.setProperty('--popover', '#FFFFFF');
		root.style.setProperty('--popover-foreground', '#18181B');
		root.style.setProperty('--secondary', secondaryBg);
		root.style.setProperty('--secondary-foreground', '#18181B');
		root.style.setProperty('--muted', mutedBg);
		root.style.setProperty('--muted-foreground', '#71717A');
		root.style.setProperty('--destructive', '#DC2626');
		root.style.setProperty('--border', borderCol);
		root.style.setProperty('--input', borderCol);

		// Light Mode Sidebar Style
		root.style.setProperty('--sidebar-primary', primary);
		root.style.setProperty('--sidebar-primary-foreground', primaryFg);
		root.style.setProperty('--sidebar-ring', primary);

		if (cfg.sidebar_style === 'dark') {
			root.style.setProperty('--sidebar', '#141418');
			root.style.setProperty('--sidebar-foreground', '#F4F4F5');
			root.style.setProperty('--sidebar-border', '#26262E');
			root.style.setProperty('--sidebar-accent', '#202028');
			root.style.setProperty('--sidebar-accent-foreground', '#FFFFFF');
		} else if (cfg.sidebar_style === 'white') {
			root.style.setProperty('--sidebar', '#FFFFFF');
			root.style.setProperty('--sidebar-foreground', '#18181B');
			root.style.setProperty('--sidebar-border', borderCol);
			root.style.setProperty('--sidebar-accent', softTint);
			root.style.setProperty('--sidebar-accent-foreground', deepAccentText);
		} else {
			root.style.setProperty('--sidebar', surfaceBg);
			root.style.setProperty('--sidebar-foreground', '#18181B');
			root.style.setProperty('--sidebar-border', borderCol);
			root.style.setProperty('--sidebar-accent', softTint);
			root.style.setProperty('--sidebar-accent-foreground', deepAccentText);
		}
	}

	// Corner Radius Preset
	const radiusMap: Record<RadiusPreset, string> = {
		sharp: '0.375rem',
		balanced: '0.625rem',
		rounded: '0.9rem'
	};
	root.style.setProperty('--radius', radiusMap[cfg.radius_preset] ?? '0.625rem');

	// Typography Preset
	const fontMap: Record<FontPreset, string> = {
		system: "'Plus Jakarta Sans', ui-sans-serif, system-ui, -apple-system, BlinkMacSystemFont, sans-serif",
		geometric: "'Inter', 'SF Pro Text', 'Helvetica Neue', Arial, sans-serif",
		humanist: "'Segoe UI', 'Ubuntu', 'Noto Sans', 'Liberation Sans', sans-serif",
		mono_accent: "'DM Sans', 'Trebuchet MS', system-ui, sans-serif"
	};
	root.style.fontFamily = fontMap[cfg.font_preset] ?? fontMap.system;
	root.dataset.fontPreset = cfg.font_preset;
}

class BrandingState {
	config = $state<BrandingConfig>({ ...DEFAULT_BRANDING });
	saved = $state<BrandingConfig>({ ...DEFAULT_BRANDING });
	loaded = $state(false);
	previewing = $state(false);

	headerDisplay = $derived(
		this.config.header_title.trim() ||
			(this.config.app_subtitle.trim()
				? `${this.config.app_name} — ${this.config.app_subtitle}`
				: this.config.app_name)
	);

	footerDisplay = $derived.by(() => {
		if (this.config.footer_text.trim()) return this.config.footer_text.trim();
		const owner = this.config.organization.trim() || this.config.app_name;
		return `© ${new Date().getFullYear()} ${owner}`;
	});

	faviconHref = $derived.by(() => {
		if (this.config.favicon_data_url) return this.config.favicon_data_url;
		if (this.config.logo_mode === 'image' && this.config.logo_data_url) {
			return this.config.logo_data_url;
		}

		const bg = this.config.accent_color;
		const fg = pickReadableForeground(bg);
		const iconBody = getLogoIconSvg(this.config.logo_icon).replaceAll('currentColor', fg);

		let frame = `<rect x="1.5" y="1.5" width="29" height="29" rx="8" fill="${bg}"/>`;
		if (this.config.logo_shape === 'circle') {
			frame = `<circle cx="16" cy="16" r="14.5" fill="${bg}"/>`;
		} else if (this.config.logo_shape === 'hexagon') {
			frame = `<polygon points="16,1.5 28.6,8.75 28.6,23.25 16,30.5 3.4,23.25 3.4,8.75" fill="${bg}"/>`;
		} else if (this.config.logo_shape === 'plain') {
			const plainSvg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">${getLogoIconSvg(this.config.logo_icon).replaceAll('currentColor', bg)}</svg>`;
			return `data:image/svg+xml;utf8,${encodeURIComponent(plainSvg)}`;
		}

		const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">${frame}<g transform="translate(5.2,5.2) scale(0.9)">${iconBody}</g></svg>`;
		return `data:image/svg+xml;utf8,${encodeURIComponent(svg)}`;
	});

	constructor() {
		if (typeof window !== 'undefined') {
			try {
				const raw = localStorage.getItem(CACHE_KEY);
				if (raw) {
					const parsed = sanitizeBranding(JSON.parse(raw) as Partial<BrandingConfig>);
					this.config = parsed;
					this.saved = { ...parsed };
				}
			} catch {
				// Ignore corrupted localStorage cache
			}
			theme.registerApplyHook(() => {
				applyThemeToDocument(this.config, theme.mode);
			});
			applyThemeToDocument(this.config, theme.mode);
		}
	}

	pageTitle(section: string): string {
		const brand = this.config.app_name || 'Brisk';
		return section ? `${section} — ${brand}` : brand;
	}

	private persistCache(cfg: BrandingConfig): void {
		if (typeof localStorage === 'undefined') return;
		try {
			localStorage.setItem(CACHE_KEY, JSON.stringify(cfg));
		} catch {
			// Quota exceeded or private storage blocked
		}
	}

	hydrateFromFrontendConfig(frontendConfig?: Record<string, unknown> | null): void {
		if (!frontendConfig || typeof frontendConfig !== 'object') return;
		const raw = frontendConfig.brisk_branding;
		if (typeof frontendConfig.locale_default === 'string') {
			i18n.syncFromLocaleCode(frontendConfig.locale_default);
		}
		if (!raw || typeof raw !== 'object') return;

		const orgFallback =
			typeof frontendConfig.organization === 'string' ? frontendConfig.organization : '';
		const next = sanitizeBranding({
			...(raw as Partial<BrandingConfig>),
			organization:
				(raw as Partial<BrandingConfig>).organization || orgFallback || this.saved.organization
		});

		this.saved = { ...next };
		this.loaded = true;

		if (!this.previewing) {
			this.config = { ...next };
			this.persistCache(next);
			applyThemeToDocument(next);
		}
	}

	async refresh(): Promise<BrandingApiPayload | null> {
		try {
			const res = await api.get<BrandingApiPayload>(`/api/v1/branding?_ts=${Date.now()}`);
			const next = sanitizeBranding({
				...res.branding,
				organization: res.branding?.organization || res.system?.organization || ''
			});
			this.saved = { ...next };
			this.loaded = true;
			if (res.system?.locale_default) {
				i18n.syncFromLocaleCode(res.system.locale_default);
			}
			if (!this.previewing) {
				this.config = { ...next };
				this.persistCache(next);
				applyThemeToDocument(next);
			}
			return res;
		} catch {
			return null;
		}
	}

	preview(draft: Partial<BrandingConfig>): void {
		this.previewing = true;
		const next = sanitizeBranding({ ...this.config, ...draft });
		this.config = next;
		applyThemeToDocument(next);
	}

	revertPreview(): void {
		this.previewing = false;
		this.config = { ...this.saved };
		applyThemeToDocument(this.config);
	}

	commitSaved(savedPayload: BrandingApiPayload): BrandingConfig {
		const next = sanitizeBranding({
			...savedPayload.branding,
			organization:
				savedPayload.branding?.organization || savedPayload.system?.organization || ''
		});
		this.previewing = false;
		this.saved = { ...next };
		this.config = { ...next };
		this.loaded = true;
		if (savedPayload.system?.locale_default) {
			i18n.syncFromLocaleCode(savedPayload.system.locale_default);
		}
		this.persistCache(next);
		applyThemeToDocument(next);
		return next;
	}
}

export const branding = new BrandingState();
