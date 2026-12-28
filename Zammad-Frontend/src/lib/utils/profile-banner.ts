export type BannerPresetKey =
	| 'default'
	| 'ocean'
	| 'sunset'
	| 'emerald'
	| 'violet'
	| 'rose'
	| 'midnight'
	| 'amber';

export interface ProfileBanner {
	mode: 'preset' | 'image';
	preset: BannerPresetKey;
	image: string;
}

export interface BannerPresetOption {
	key: BannerPresetKey;
	label: string;
	background: string;
	isDark: boolean;
}

export const DEFAULT_PROFILE_BANNER: ProfileBanner = {
	mode: 'preset',
	preset: 'default',
	image: ''
};

export const MAX_BANNER_UPLOAD_BYTES = 1_048_576; // 1 MB
const MAX_BANNER_WIDTH = 1200;
const MAX_BANNER_HEIGHT = 420;
const TARGET_DATA_URL_LENGTH = 900_000; // ~660 KB binary so JSON/DB stays snappy

export const BANNER_PRESETS: BannerPresetOption[] = [
	{
		key: 'default',
		label: 'Default',
		background: 'linear-gradient(135deg, rgba(255,62,0,0.12) 0%, rgba(255,62,0,0.03) 50%, transparent 100%)',
		isDark: false
	},
	{
		key: 'ocean',
		label: 'Ocean',
		background: 'linear-gradient(125deg, #0ea5e9 0%, #2563eb 52%, #1e3a8a 100%)',
		isDark: true
	},
	{
		key: 'sunset',
		label: 'Sunset',
		background: 'linear-gradient(125deg, #fb923c 0%, #f43f5e 52%, #881337 100%)',
		isDark: true
	},
	{
		key: 'emerald',
		label: 'Emerald',
		background: 'linear-gradient(125deg, #10b981 0%, #0d9488 55%, #064e3b 100%)',
		isDark: true
	},
	{
		key: 'violet',
		label: 'Violet',
		background: 'linear-gradient(125deg, #8b5cf6 0%, #6366f1 52%, #312e81 100%)',
		isDark: true
	},
	{
		key: 'rose',
		label: 'Rose Gold',
		background: 'linear-gradient(125deg, #fda4af 0%, #fb7185 48%, #be123c 100%)',
		isDark: true
	},
	{
		key: 'amber',
		label: 'Warm Amber',
		background: 'linear-gradient(125deg, #fbbf24 0%, #f59e0b 52%, #9a3412 100%)',
		isDark: true
	},
	{
		key: 'midnight',
		label: 'Midnight',
		background: 'linear-gradient(125deg, #334155 0%, #0f172a 55%, #020617 100%)',
		isDark: true
	}
];

export function normalizeBanner(raw?: Partial<ProfileBanner> | null): ProfileBanner {
	const presetKeys = new Set<string>(BANNER_PRESETS.map((p) => p.key));
	const mode = raw?.mode === 'image' && raw?.image ? 'image' : 'preset';
	const preset = raw?.preset && presetKeys.has(raw.preset) ? (raw.preset as BannerPresetKey) : 'default';
	const image = mode === 'image' ? String(raw?.image ?? '') : '';
	return { mode, preset, image };
}

export function getBannerPreset(key?: string | null): BannerPresetOption {
	return BANNER_PRESETS.find((p) => p.key === key) ?? BANNER_PRESETS[0];
}

export function getBannerBackgroundStyle(banner?: Partial<ProfileBanner> | null): string {
	const normalized = normalizeBanner(banner);
	if (normalized.mode === 'image' && normalized.image) {
		return `background-image: url('${normalized.image}'); background-size: cover; background-position: center;`;
	}
	return `background: ${getBannerPreset(normalized.preset).background};`;
}

export function isBannerDark(banner?: Partial<ProfileBanner> | null): boolean {
	const normalized = normalizeBanner(banner);
	if (normalized.mode === 'image' && normalized.image) return true;
	return getBannerPreset(normalized.preset).isDark;
}

export function compressBannerImage(file: File): Promise<string> {
	return new Promise((resolve, reject) => {
		if (!['image/png', 'image/jpeg', 'image/webp'].includes(file.type)) {
			reject(new Error('Format gambar harus PNG, JPG, atau WebP.'));
			return;
		}
		if (file.size > MAX_BANNER_UPLOAD_BYTES) {
			reject(new Error('Ukuran gambar banner maksimal 1 MB.'));
			return;
		}

		const reader = new FileReader();
		reader.onerror = () => reject(new Error('Gagal membaca file gambar.'));
		reader.onload = () => {
			const img = new Image();
			img.onerror = () => reject(new Error('File gambar tidak valid atau rusak.'));
			img.onload = () => {
				const scale = Math.min(1, MAX_BANNER_WIDTH / img.width, MAX_BANNER_HEIGHT / img.height);
				const width = Math.max(1, Math.round(img.width * scale));
				const height = Math.max(1, Math.round(img.height * scale));

				const canvas = document.createElement('canvas');
				canvas.width = width;
				canvas.height = height;
				const ctx = canvas.getContext('2d');
				if (!ctx) {
					reject(new Error('Browser tidak mendukung kompresi gambar.'));
					return;
				}
				ctx.imageSmoothingEnabled = true;
				ctx.imageSmoothingQuality = 'high';
				ctx.drawImage(img, 0, 0, width, height);

				// Prefer WebP for sharper gradients & smaller file size; fallback to JPEG
				const tryEncode = (mime: string, quality: number) => canvas.toDataURL(mime, quality);
				let dataUrl = tryEncode('image/webp', 0.86);
				if (!dataUrl.startsWith('data:image/webp')) {
					dataUrl = tryEncode('image/jpeg', 0.86);
				}

				const mime = dataUrl.startsWith('data:image/webp') ? 'image/webp' : 'image/jpeg';
				let quality = 0.8;
				while (dataUrl.length > TARGET_DATA_URL_LENGTH && quality >= 0.56) {
					dataUrl = tryEncode(mime, quality);
					quality -= 0.08;
				}

				resolve(dataUrl);
			};
			img.src = String(reader.result);
		};
		reader.readAsDataURL(file);
	});
}
