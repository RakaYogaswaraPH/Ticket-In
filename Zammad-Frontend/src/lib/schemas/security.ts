import { z } from 'zod';

export const loginSchema = z.object({
	username: z.string().trim().min(1, 'Email atau username wajib diisi.'),
	password: z.string().min(1, 'Kata sandi wajib diisi.'),
	rememberMe: z.boolean().default(false)
});

export const ticketCreateSchema = z.object({
	title: z
		.string()
		.trim()
		.min(3, 'Judul keluhan minimal 3 karakter.')
		.max(200, 'Judul keluhan maksimal 200 karakter.'),
	body: z.string().trim().min(3, 'Deskripsi keluhan minimal 3 karakter.'),
	priorityId: z.string().min(1, 'Prioritas wajib dipilih.')
});

export const ticketReplySchema = z.object({
	body: z.string().trim().max(20_000, 'Pesan terlalu panjang.'),
	internal: z.boolean().default(false)
});

export const PASSWORD_RULES = [
	{ key: 'length', label: 'Minimal 8 karakter', test: (v: string) => v.length >= 8 },
	{ key: 'upper', label: 'Minimal 1 huruf besar (A–Z)', test: (v: string) => /[A-Z]/.test(v) },
	{ key: 'lower', label: 'Minimal 1 huruf kecil (a–z)', test: (v: string) => /[a-z]/.test(v) },
	{ key: 'number', label: 'Minimal 1 angka (0–9)', test: (v: string) => /\d/.test(v) },
	{
		key: 'symbol',
		label: 'Minimal 1 simbol (!@#$%^&* dll.)',
		test: (v: string) => /[^A-Za-z0-9\s]/.test(v)
	}
] as const;

export function isStrongPassword(value: string): boolean {
	return PASSWORD_RULES.every((rule) => rule.test(value));
}

export const profileUpdateSchema = z.object({
	firstname: z.string().trim().min(1, 'Nama depan wajib diisi.').max(10, 'Nama depan maksimal 10 karakter.'),
	lastname: z.string().trim().max(20, 'Nama belakang maksimal 20 karakter.').default(''),
	email: z.string().trim().email('Format email tidak valid.').max(30, 'Email maksimal 30 karakter.'),
	phone: z
		.string()
		.trim()
		.max(16, 'Nomor telepon maksimal 16 karakter.')
		.refine((val) => !val || /^[0-9+\-\s]+$/.test(val), {
			message: 'Nomor telepon hanya boleh berisi angka, spasi, +, atau -.'
		})
		.default(''),
	mobile: z.string().trim().max(16, 'Nomor HP maksimal 16 karakter.').default(''),
	department: z.string().trim().max(30, 'Departemen maksimal 30 karakter.').default(''),
	password: z
		.string()
		.optional()
		.default('')
		.refine((val) => !val || isStrongPassword(val), {
			message:
				'Kata sandi harus minimal 8 karakter dan mengandung huruf besar, huruf kecil, angka, serta simbol.'
		})
});
