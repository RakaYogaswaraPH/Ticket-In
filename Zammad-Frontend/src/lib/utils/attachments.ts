import type { ZammadArticleAttachment } from '#lib/types/zammad.js';

export const MAX_ATTACHMENT_SIZE_BYTES = 10 * 1024 * 1024; // 10 MB
export const MAX_ATTACHMENTS_PER_MESSAGE = 5;

const BLOCKED_EXTENSIONS = new Set([
	'exe',
	'bat',
	'cmd',
	'sh',
	'bash',
	'zsh',
	'msi',
	'vbs',
	'vbe',
	'js',
	'mjs',
	'cjs',
	'jsx',
	'ts',
	'ps1',
	'psm1',
	'scr',
	'com',
	'pif',
	'jar',
	'php',
	'py',
	'rb',
	'pl',
	'dll',
	'so',
	'dylib',
	'html',
	'htm',
	'xhtml',
	'svg',
	'hta',
	'apk',
	'deb',
	'rpm'
]);

const ALLOWED_EXTENSIONS = new Set([
	'png',
	'jpg',
	'jpeg',
	'gif',
	'webp',
	'pdf',
	'txt',
	'csv',
	'md',
	'rtf',
	'doc',
	'docx',
	'xls',
	'xlsx',
	'ppt',
	'pptx',
	'odt',
	'ods',
	'zip',
	'rar',
	'7z'
]);

const SAFE_INLINE_IMAGE_MIMES = new Set([
	'image/png',
	'image/jpeg',
	'image/jpg',
	'image/gif',
	'image/webp'
]);

export const SAFE_FILE_ACCEPT =
	'.png,.jpg,.jpeg,.gif,.webp,.pdf,.txt,.csv,.md,.rtf,.doc,.docx,.xls,.xlsx,.ppt,.pptx,.odt,.ods,.zip,.rar,.7z';

export interface PendingAttachment {
	id: string;
	filename: string;
	size: number;
	mimeType: string;
	base64Data: string;
	previewUrl?: string;
	isImage: boolean;
}

export function sanitizeFilename(name: string): string {
	return name.replace(/[/\\?%*:|"<>]/g, '_').trim() || 'lampiran';
}

export function getExtension(filename: string): string {
	const parts = filename.toLowerCase().split('.');
	return parts.length > 1 ? parts[parts.length - 1] : '';
}

export function validateAttachmentFile(file: File): string | null {
	const ext = getExtension(file.name);
	if (!ext || BLOCKED_EXTENSIONS.has(ext) || !ALLOWED_EXTENSIONS.has(ext)) {
		return `Format file "${file.name}" tidak diizinkan demi keamanan. Gunakan gambar (PNG/JPG/GIF/WEBP), dokumen (PDF/TXT/CSV/Office), atau arsip (ZIP/RAR/7Z).`;
	}

	if (file.size <= 0) {
		return `File "${file.name}" kosong.`;
	}

	if (file.size > MAX_ATTACHMENT_SIZE_BYTES) {
		return `Ukuran file "${file.name}" melebihi batas maksimal 10 MB.`;
	}

	return null;
}

export function fileToPendingAttachment(file: File): Promise<PendingAttachment> {
	return new Promise((resolve, reject) => {
		const reader = new FileReader();
		reader.onload = () => {
			const result = String(reader.result ?? '');
			const commaIdx = result.indexOf(',');
			const base64Data = commaIdx >= 0 ? result.slice(commaIdx + 1) : result;
			const mimeType = file.type || 'application/octet-stream';
			const isImage = SAFE_INLINE_IMAGE_MIMES.has(mimeType.toLowerCase());

			resolve({
				id: `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
				filename: sanitizeFilename(file.name),
				size: file.size,
				mimeType,
				base64Data,
				previewUrl: isImage ? result : undefined,
				isImage
			});
		};
		reader.onerror = () => reject(new Error(`Gagal membaca file "${file.name}".`));
		reader.readAsDataURL(file);
	});
}

export function getAttachmentMime(att: ZammadArticleAttachment): string {
	const prefs = att.preferences ?? {};
	return (
		prefs['Content-Type'] ??
		prefs['Mime-Type'] ??
		prefs['content-type'] ??
		prefs['mime-type'] ??
		''
	).toLowerCase();
}

export function isImageAttachment(att: ZammadArticleAttachment): boolean {
	const mime = getAttachmentMime(att);
	if (SAFE_INLINE_IMAGE_MIMES.has(mime)) return true;
	const ext = getExtension(att.filename);
	return ['png', 'jpg', 'jpeg', 'gif', 'webp'].includes(ext);
}

export function formatFileSize(size?: string | number): string {
	if (size === undefined || size === null) return '';
	const num = typeof size === 'number' ? size : Number(size);
	if (Number.isNaN(num)) return String(size);
	if (num < 1024) return `${num} B`;
	if (num < 1024 * 1024) return `${(num / 1024).toFixed(1)} KB`;
	return `${(num / (1024 * 1024)).toFixed(1)} MB`;
}
