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

export const profileUpdateSchema = z.object({
	firstname: z.string().trim().min(1, 'Nama depan wajib diisi.').max(100),
	lastname: z.string().trim().max(100).default(''),
	email: z.string().trim().email('Format email tidak valid.'),
	phone: z.string().trim().max(50).default(''),
	mobile: z.string().trim().max(50).default(''),
	department: z.string().trim().max(100).default(''),
	password: z.string().optional().default('')
});
