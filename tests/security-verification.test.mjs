import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import http from 'node:http';
import https from 'node:https';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { sanitizeHtml } from '../Zammad-Frontend/src/lib/utils/sanitize.ts';
import {
	validateAttachmentFile,
	sanitizeFilename,
	MAX_ATTACHMENT_SIZE_BYTES
} from '../Zammad-Frontend/src/lib/utils/attachments.ts';
import { isStrongPassword, profileUpdateSchema } from '../Zammad-Frontend/src/lib/schemas/security.ts';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT_DIR = path.resolve(__dirname, '..');

const FRONTEND_URL = process.env.QA_FRONTEND_URL || 'http://localhost:3000';
const BACKEND_URL = process.env.QA_BACKEND_URL || 'http://127.0.0.1:8000';
const CUSTOMER_EMAIL = process.env.QA_CUSTOMER_EMAIL || '';
const CUSTOMER_PASSWORD = process.env.QA_CUSTOMER_PASSWORD || '';
const AGENT_EMAIL = process.env.QA_AGENT_EMAIL || '';
const AGENT_PASSWORD = process.env.QA_AGENT_PASSWORD || '';
const OTHER_TICKET_ID = process.env.QA_OTHER_TICKET_ID || '';
const ENABLE_RATE_LIMIT_TEST = process.env.QA_ENABLE_RATE_LIMIT_TEST === 'true';

function readProjectFile(relPath) {
	return fs.readFileSync(path.join(ROOT_DIR, relPath), 'utf8');
}

function rawRequest(urlStr, { method = 'GET', headers = {}, body = undefined, timeoutMs = 5000 } = {}) {
	return new Promise((resolve, reject) => {
		const url = new URL(urlStr);
		const transport = url.protocol === 'https:' ? https : http;
		const req = transport.request(
			{
				protocol: url.protocol,
				hostname: url.hostname,
				port: url.port,
				path: `${url.pathname}${url.search}`,
				method,
				headers,
				timeout: timeoutMs
			},
			(res) => {
				const chunks = [];
				res.on('data', (chunk) => chunks.push(chunk));
				res.on('end', () => {
					const text = Buffer.concat(chunks).toString('utf8');
					resolve({
						status: res.statusCode || 0,
						headers: res.headers,
						rawHeaders: res.rawHeaders,
						body: text
					});
				});
			}
		);
		req.on('timeout', () => {
			req.destroy(new Error(`Timeout after ${timeoutMs}ms: ${method} ${urlStr}`));
		});
		req.on('error', reject);
		if (body !== undefined) req.write(body);
		req.end();
	});
}

function getHeaderValues(rawHeaders, headerName) {
	const target = headerName.toLowerCase();
	const values = [];
	for (let i = 0; i < rawHeaders.length; i += 2) {
		if (rawHeaders[i].toLowerCase() === target) {
			values.push(rawHeaders[i + 1]);
		}
	}
	return values;
}

function mergeCookies(existing, setCookieHeaders) {
	const jar = new Map();
	if (existing) {
		for (const part of existing.split(';')) {
			const idx = part.indexOf('=');
			if (idx > 0) jar.set(part.slice(0, idx).trim(), part.slice(idx + 1).trim());
		}
	}
	for (const line of setCookieHeaders || []) {
		const pair = line.split(';')[0];
		const idx = pair.indexOf('=');
		if (idx > 0) jar.set(pair.slice(0, idx).trim(), pair.slice(idx + 1).trim());
	}
	return Array.from(jar.entries())
		.map(([k, v]) => `${k}=${v}`)
		.join('; ');
}

async function loginSession(email, password) {
	const initRes = await rawRequest(`${FRONTEND_URL}/api/v1/signshow?_ts=${Date.now()}`);
	let cookie = mergeCookies('', initRes.headers['set-cookie']);
	let csrf = initRes.headers['csrf-token'] || '';

	const loginRes = await rawRequest(`${FRONTEND_URL}/api/v1/signin`, {
		method: 'POST',
		headers: {
			'Content-Type': 'application/json',
			Accept: 'application/json',
			Cookie: cookie,
			'X-CSRF-Token': String(csrf)
		},
		body: JSON.stringify({
			username: email,
			password,
			remember_me: false,
			fingerprint: 'qa-security-verification'
		})
	});

	cookie = mergeCookies(cookie, loginRes.headers['set-cookie']);
	csrf = loginRes.headers['csrf-token'] || csrf;
	return { status: loginRes.status, cookie, csrf: String(csrf), body: loginRes.body };
}

describe('1. Live HTTP Security Headers, Cookie Flags & CORS', () => {
	it('Frontend GET / memiliki X-Content-Type-Options: nosniff', async () => {
		const res = await rawRequest(`${FRONTEND_URL}/`);
		assert.equal(res.status, 200);
		assert.equal(res.headers['x-content-type-options'], 'nosniff');
	});

	it('Frontend GET / memiliki Referrer-Policy dan Permissions-Policy', async () => {
		const res = await rawRequest(`${FRONTEND_URL}/`);
		assert.ok(res.headers['referrer-policy'], 'Referrer-Policy header tidak ditemukan');
		assert.ok(res.headers['permissions-policy'], 'Permissions-Policy header tidak ditemukan');
	});

	it('Frontend GET / memiliki X-Frame-Options', async () => {
		const res = await rawRequest(`${FRONTEND_URL}/`);
		assert.ok(res.headers['x-frame-options'], 'X-Frame-Options tidak ditemukan pada halaman statis /');
	});

	it('Frontend GET / memiliki CSP lengkap (default-src, script-src, object-src)', async () => {
		const res = await rawRequest(`${FRONTEND_URL}/`);
		const csp = getHeaderValues(res.rawHeaders, 'content-security-policy').join('; ');
		assert.match(csp, /\bdefault-src\b/i, `CSP tidak memiliki default-src: "${csp}"`);
		assert.match(csp, /\bscript-src\b/i, `CSP tidak memiliki script-src: "${csp}"`);
		assert.match(csp, /\bobject-src\b/i, `CSP tidak memiliki object-src: "${csp}"`);
	});

	it('Frontend GET / memiliki Strict-Transport-Security (HSTS)', async () => {
		const res = await rawRequest(`${FRONTEND_URL}/`);
		assert.ok(
			res.headers['strict-transport-security'],
			'Strict-Transport-Security tidak ditemukan (wajib diaktifkan pada deployment HTTPS produksi)'
		);
	});

	it('Frontend GET / tidak membocorkan nomor versi Nginx pada header Server', async () => {
		const res = await rawRequest(`${FRONTEND_URL}/`);
		const serverHeader = String(res.headers['server'] || '');
		assert.doesNotMatch(
			serverHeader,
			/nginx\/\d/i,
			`Versi server terekspos pada header Server: "${serverHeader}"`
		);
	});

	it('API proxy /api/v1/signshow tidak mengirim duplikasi header CSP / X-XSS-Protection yang konflik', async () => {
		const res = await rawRequest(`${FRONTEND_URL}/api/v1/signshow`);
		assert.equal(res.status, 200);
		const cspValues = getHeaderValues(res.rawHeaders, 'content-security-policy');
		const xssValues = getHeaderValues(res.rawHeaders, 'x-xss-protection');
		assert.equal(
			cspValues.length,
			1,
			`Ditemukan ${cspValues.length} header Content-Security-Policy (seharusnya 1): ${JSON.stringify(cspValues)}`
		);
		assert.ok(
			xssValues.length <= 1,
			`Ditemukan ${xssValues.length} header X-XSS-Protection yang berpotensi konflik (seharusnya <= 1): ${JSON.stringify(xssValues)}`
		);
	});

	it('Session cookie memiliki flag HttpOnly', async () => {
		const res = await rawRequest(`${FRONTEND_URL}/api/v1/signshow`);
		const cookies = res.headers['set-cookie'] || [];
		assert.ok(cookies.length > 0, 'Tidak ada header Set-Cookie pada /api/v1/signshow');
		for (const c of cookies) {
			assert.match(c, /;\s*httponly\b/i, `Cookie tidak memiliki flag HttpOnly: ${c}`);
		}
	});

	it('Session cookie memiliki flag SameSite=Lax atau SameSite=Strict', async () => {
		const res = await rawRequest(`${FRONTEND_URL}/api/v1/signshow`);
		const cookies = res.headers['set-cookie'] || [];
		assert.ok(cookies.length > 0, 'Tidak ada header Set-Cookie pada /api/v1/signshow');
		for (const c of cookies) {
			assert.match(c, /;\s*samesite=(lax|strict)\b/i, `Cookie tidak memiliki SameSite=Lax/Strict: ${c}`);
		}
	});

	it('Session cookie memiliki flag Secure (catatan: wajib pada HTTPS produksi)', async () => {
		const res = await rawRequest(`${FRONTEND_URL}/api/v1/signshow`);
		const cookies = res.headers['set-cookie'] || [];
		assert.ok(cookies.length > 0, 'Tidak ada header Set-Cookie pada /api/v1/signshow');
		for (const c of cookies) {
			assert.match(c, /;\s*secure\b/i, `Cookie belum memiliki flag Secure: ${c}`);
		}
	});

	it('Backend internal GET /api/v1/signshow aktif dan tidak mengirim versi Nginx', async () => {
		const res = await rawRequest(`${BACKEND_URL}/api/v1/signshow`);
		assert.equal(res.status, 200);
		const serverHeader = String(res.headers['server'] || '');
		assert.doesNotMatch(serverHeader, /nginx\/\d/i, `Versi backend Nginx terekspos: ${serverHeader}`);
	});

	it('CORS menolak origin asing (GET & OPTIONS ke /api/v1/branding dan /api/v1/signshow)', async () => {
		const untrustedOrigin = 'https://untrusted.example';
		const targets = [
			{ method: 'GET', path: '/api/v1/branding' },
			{ method: 'GET', path: '/api/v1/signshow' },
			{ method: 'OPTIONS', path: '/api/v1/branding' },
			{ method: 'OPTIONS', path: '/api/v1/signshow' }
		];

		for (const target of targets) {
			const res = await rawRequest(`${FRONTEND_URL}${target.path}`, {
				method: target.method,
				headers: {
					Origin: untrustedOrigin,
					'Access-Control-Request-Method': 'GET'
				}
			});
			const acao = res.headers['access-control-allow-origin'];
			const acac = String(res.headers['access-control-allow-credentials'] || '');
			assert.equal(acao, undefined, `${target.method} ${target.path} mengirim ACAO: ${acao}`);
			assert.notEqual(acac.toLowerCase(), 'true', `${target.method} ${target.path} mengizinkan credentials cross-origin`);
		}
	});
});

describe('2. Live Unauthenticated Access Control', () => {
	const protectedEndpoints = [
		{ method: 'GET', path: '/api/v1/tickets' },
		{ method: 'GET', path: '/api/v1/activity_stream' },
		{ method: 'POST', path: '/api/v1/activity_stream/clear' },
		{ method: 'GET', path: '/api/v1/sla_reports/summary' },
		{ method: 'GET', path: '/api/v1/permissions' },
		{ method: 'GET', path: '/api/v1/users_overview' },
		{ method: 'GET', path: '/api/v1/ticket_open_count' },
		{ method: 'GET', path: '/api/v1/ticket_ratings/1' },
		{ method: 'GET', path: '/api/v1/agent_rating/1' },
		{ method: 'GET', path: '/api/v1/user_profile/1' }
	];

	for (const ep of protectedEndpoints) {
		it(`${ep.method} ${ep.path} menolak request tanpa autentikasi (401/403)`, async () => {
			const res = await rawRequest(`${FRONTEND_URL}${ep.path}`, {
				method: ep.method,
				headers: { Accept: 'application/json' }
			});
			assert.ok(
				res.status === 401 || res.status === 403,
				`Expected 401/403 for unauthenticated ${ep.method} ${ep.path}, got ${res.status}`
			);
		});
	}

	it('Route AI Chat yang belum di-mount mengembalikan 404 atau 401/403', async () => {
		for (const p of ['/api/v1/ai_chat/config', '/api/v1/ai_chat/admin/config']) {
			const res = await rawRequest(`${FRONTEND_URL}${p}`, {
				headers: { Accept: 'application/json' }
			});
			assert.ok(
				[404, 401, 403].includes(res.status),
				`Unexpected status ${res.status} for ${p}`
			);
		}
	});
});

describe('3. Static RBAC & Authorization Guard Verification (Backend Overlay)', () => {
	it('CRIT-01: ActivityStreamController#clear mewajibkan otorisasi Admin', () => {
		const src = readProjectFile('Zammad-Backend/app/controllers/activity_stream_controller.rb');
		const clearMatch = src.match(/def clear[\s\S]*?\n  end/);
		assert.ok(clearMatch, 'Method clear tidak ditemukan');
		const body = clearMatch[0];
		assert.match(
			src,
			/authenticate_and_authorize!|permissions\?\(['"]admin['"]\)|authorize!|authorize_admin!/,
			'ActivityStreamController#clear tidak memiliki guard otorisasi Admin (CRIT-01)'
		);
		assert.match(
			body,
			/permissions\?\(['"]admin['"]\)|authorize!|authorize_admin!/,
			'Body ActivityStreamController#clear langsung memanggil ActivityStream.delete_all tanpa cek role Admin (CRIT-01)'
		);
	});

	it('CRIT-01: TicketOpenCountController#clear_activity mewajibkan otorisasi Admin', () => {
		const src = readProjectFile('Zammad-Backend/app/controllers/ticket_open_count_controller.rb');
		const clearMatch = src.match(/def clear_activity[\s\S]*?\n  end/);
		assert.ok(clearMatch, 'Method clear_activity tidak ditemukan');
		assert.match(
			clearMatch[0],
			/permissions\?\(['"]admin['"]\)|authorize!|authorize_admin!/,
			'TicketOpenCountController#clear_activity tidak memiliki guard otorisasi Admin (CRIT-01)'
		);
	});

	it('HIGH-01: TicketRatingsController#show memanggil authorize!(ticket, :show?)', () => {
		const src = readProjectFile('Zammad-Backend/app/controllers/ticket_ratings_controller.rb');
		const showMatch = src.match(/def show[\s\S]*?\n  end/);
		assert.ok(showMatch, 'Method show tidak ditemukan');
		assert.match(
			showMatch[0],
			/authorize!\(ticket,\s*:show\?\)/,
			'TicketRatingsController#show tidak memanggil authorize!(ticket, :show?) (HIGH-01)'
		);
	});

	it('HIGH-01: TicketRatingsController#agent_summary tidak mengekspos email/judul tiket ke non-admin', () => {
		const src = readProjectFile('Zammad-Backend/app/controllers/ticket_ratings_controller.rb');
		const match = src.match(/def agent_summary[\s\S]*?\n  end/);
		assert.ok(match, 'Method agent_summary tidak ditemukan');
		assert.match(
			match[0],
			/viewer_is_admin|is_self|permissions\?\(['"]admin['"]\)/,
			'TicketRatingsController#agent_summary membocorkan email/ticket_title/customer_name tanpa cek admin/is_self (HIGH-01)'
		);
	});

	it('HIGH-02: TelegramRatingHandler#handle_callback memverifikasi chat_id terhadap tiket', () => {
		const src = readProjectFile('Zammad-Backend/lib/telegram_rating_handler.rb');
		const match = src.match(/def self\.handle_callback[\s\S]*?\n  rescue/);
		assert.ok(match, 'Method handle_callback tidak ditemukan');
		assert.match(
			match[0],
			/preferences.*telegram.*chat_id|ticket_chat_id|valid_ticket_chat\?/,
			'TelegramRatingHandler#handle_callback tidak memverifikasi kecocokan chat_id tiket (HIGH-02)'
		);
	});

	it('HIGH-03: SlaReportsController#ticket_sla memanggil authorize!(ticket, :show?)', () => {
		const src = readProjectFile('Zammad-Backend/app/controllers/sla_reports_controller.rb');
		const match = src.match(/def ticket_sla[\s\S]*?\n  end/);
		assert.ok(match, 'Method ticket_sla tidak ditemukan');
		assert.match(
			match[0],
			/authorize!\(ticket,\s*:show\?\)/,
			'SlaReportsController#ticket_sla belum memanggil authorize!(ticket, :show?) untuk group-scoping (HIGH-03)'
		);
	});

	it('HIGH-04: AIChatController#admin_show tidak mengembalikan plaintext api_key', () => {
		const src = readProjectFile('Zammad-Backend/app/controllers/ai_chat_controller.rb');
		const match = src.match(/def admin_show[\s\S]*?\n  end/);
		assert.ok(match, 'Method admin_show tidak ditemukan');
		assert.doesNotMatch(
			match[0],
			/^\s*api_key:\s*raw_key,/m,
			'AIChatController#admin_show masih mengembalikan plaintext api_key di response JSON (HIGH-04)'
		);
	});
});

describe('4. Input Escaping, Sanitization & File Upload Allowlist Verification', () => {
	it('sanitizeHtml mempertahankan format aman dan menghapus tag terlarang', () => {
		assert.equal(sanitizeHtml('<b>test</b>'), '<b>test</b>');
		const cleaned = sanitizeHtml('<form>input</form><iframe>x</iframe><object>y</object><embed src="z">');
		assert.doesNotMatch(cleaned, /<(form|iframe|object|embed)\b/i);
		const escaped = sanitizeHtml('nilai < 10 & > 5');
		assert.ok(escaped.includes('&lt;') && escaped.includes('&gt;') && escaped.includes('&amp;'));
	});

	it('validateAttachmentFile mengizinkan ekstensi aman dalam batas ukuran', () => {
		assert.equal(validateAttachmentFile({ name: 'report.pdf', size: 1024 }), null);
		assert.equal(validateAttachmentFile({ name: 'screenshot.png', size: 2048 }), null);
		assert.equal(validateAttachmentFile({ name: 'notes.txt', size: 128 }), null);
	});

	it('validateAttachmentFile menolak ekstensi terlarang, ekstensi ganda, file kosong, dan file >10MB', () => {
		const rejected = ['logo.svg', 'page.html', 'tool.exe', 'script.php', 'doc.pdf.exe', 'photo.png.svg'];
		for (const name of rejected) {
			assert.ok(
				validateAttachmentFile({ name, size: 1024 }) !== null,
				`Seharusnya menolak file ${name}`
			);
		}
		assert.ok(validateAttachmentFile({ name: 'empty.pdf', size: 0 }) !== null);
		assert.ok(validateAttachmentFile({ name: 'huge.pdf', size: MAX_ATTACHMENT_SIZE_BYTES + 1 }) !== null);
	});

	it('sanitizeFilename membersihkan karakter path separator dan karakter berbahaya', () => {
		const out = sanitizeFilename('../../etc/test.png');
		assert.ok(!out.includes('/') && !out.includes('\\'));
	});

	it('Validasi kekuatan password menolak password lemah dan menerima password kuat', () => {
		assert.equal(isStrongPassword('Weak123'), false);
		assert.equal(isStrongPassword('Str0ng!Pass'), true);
		const bad = profileUpdateSchema.safeParse({
			firstname: 'Test',
			email: 'test@example.com',
			password: 'weak'
		});
		assert.equal(bad.success, false);
	});

	it('HIGH-05: CustomProfileController menolak SVG data URL pada branding upload', () => {
		const src = readProjectFile('Zammad-Backend/app/controllers/custom_profile_controller.rb');
		const line = src.split('\n').find((l) => l.includes('SAFE_IMAGE_DATA_URL')) || '';
		assert.doesNotMatch(
			line,
			/svg\\?\+xml/i,
			`SAFE_IMAGE_DATA_URL masih mengizinkan svg+xml: ${line.trim()}`
		);
	});

	it('HIGH-05: CustomProfileController#show_banner memakai Cache-Control private (bukan public)', () => {
		const src = readProjectFile('Zammad-Backend/app/controllers/custom_profile_controller.rb');
		const match = src.match(/def show_banner[\s\S]*?\n  end/);
		assert.ok(match, 'Method show_banner tidak ditemukan');
		assert.doesNotMatch(
			match[0],
			/Cache-Control.*public/i,
			'show_banner masih mengirim Cache-Control: public tanpa sandbox CSP (HIGH-05)'
		);
	});
});

describe('5. Rate Limiting Configuration Verification', () => {
	it('Zammad-Frontend/nginx.conf mengonfigurasi limit_req untuk endpoint auth/API', () => {
		const nginxConf = readProjectFile('Zammad-Frontend/nginx.conf');
		assert.match(
			nginxConf,
			/\blimit_req(_zone)?\b/,
			'Tidak ditemukan konfigurasi rate limiting (limit_req_zone / limit_req) di nginx.conf'
		);
	});

	it('Zammad-Backend overlay mengonfigurasi Rack::Attack atau middleware throttle login', () => {
		const files = [
			'Zammad-Backend/lib/rack/middleware/secure_context.rb',
			'Zammad-Backend/lib/single_session_enforcement.rb',
			'Zammad-Backend/config/initializers/brisk_hooks.rb'
		];
		const combined = files.map((f) => readProjectFile(f)).join('\n');
		assert.match(
			combined,
			/Rack::Attack|rack-attack|\bthrottle\s*\(|\b429\b|too_many_requests/i,
			'Tidak ditemukan konfigurasi rate limiting / throttle login pada overlay backend'
		);
	});

	it('Live check HTTP 429 pada endpoint login (opt-in)', async (t) => {
		if (!ENABLE_RATE_LIMIT_TEST) {
			t.skip('Set QA_ENABLE_RATE_LIMIT_TEST=true untuk menjalankan uji burst rate limiting HTTP 429 secara terkontrol');
			return;
		}
		const statuses = [];
		for (let i = 0; i < 15; i += 1) {
			const res = await rawRequest(`${FRONTEND_URL}/api/v1/signin`, {
				method: 'POST',
				headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
				body: JSON.stringify({ username: 'qa-ratelimit-check@invalid.local', password: 'wrong' })
			});
			statuses.push(res.status);
		}
		assert.ok(statuses.includes(429), `Tidak ada HTTP 429 dalam 15 percobaan; status: ${statuses.join(',')}`);
	});
});

describe('6. Authenticated QA Integration Tests (Membutuhkan Kredensial Test)', () => {
	it('Logout menginvalidasi sesi cookie sehingga request berikutnya mengembalikan 401', async (t) => {
		if (!CUSTOMER_EMAIL || !CUSTOMER_PASSWORD) {
			t.skip('Kredensial QA_CUSTOMER_EMAIL / QA_CUSTOMER_PASSWORD belum diset');
			return;
		}
		const session = await loginSession(CUSTOMER_EMAIL, CUSTOMER_PASSWORD);
		assert.ok([200, 201].includes(session.status), `Login gagal dengan status ${session.status}`);

		await rawRequest(`${FRONTEND_URL}/api/v1/signout`, {
			method: 'DELETE',
			headers: {
				Accept: 'application/json',
				Cookie: session.cookie,
				'X-CSRF-Token': session.csrf
			}
		});

		const afterLogout = await rawRequest(`${FRONTEND_URL}/api/v1/tickets`, {
			headers: { Accept: 'application/json', Cookie: session.cookie }
		});
		assert.equal(afterLogout.status, 401, `Sesi masih aktif setelah logout: status ${afterLogout.status}`);
	});

	it('Customer ditolak (403) pada endpoint khusus Agent/Admin', async (t) => {
		if (!CUSTOMER_EMAIL || !CUSTOMER_PASSWORD) {
			t.skip('Kredensial QA_CUSTOMER_EMAIL / QA_CUSTOMER_PASSWORD belum diset');
			return;
		}
		const session = await loginSession(CUSTOMER_EMAIL, CUSTOMER_PASSWORD);
		assert.ok([200, 201].includes(session.status), `Login gagal dengan status ${session.status}`);

		try {
			for (const p of ['/api/v1/permissions', '/api/v1/sla_reports/summary', '/api/v1/users_overview']) {
				const res = await rawRequest(`${FRONTEND_URL}${p}`, {
					headers: { Accept: 'application/json', Cookie: session.cookie }
				});
				assert.equal(res.status, 403, `Customer tidak ditolak 403 pada ${p} (status=${res.status})`);
			}
		} finally {
			await rawRequest(`${FRONTEND_URL}/api/v1/signout`, {
				method: 'DELETE',
				headers: { Cookie: session.cookie, 'X-CSRF-Token': session.csrf }
			});
		}
	});

	it('Customer ditolak (403/404) saat mengakses tiket milik akun lain', async (t) => {
		if (!CUSTOMER_EMAIL || !CUSTOMER_PASSWORD || !OTHER_TICKET_ID) {
			t.skip('Set QA_CUSTOMER_EMAIL, QA_CUSTOMER_PASSWORD, dan QA_OTHER_TICKET_ID untuk uji RBAC lintas akun');
			return;
		}
		const session = await loginSession(CUSTOMER_EMAIL, CUSTOMER_PASSWORD);
		assert.ok([200, 201].includes(session.status), `Login gagal dengan status ${session.status}`);

		try {
			const ticketRes = await rawRequest(`${FRONTEND_URL}/api/v1/tickets/${OTHER_TICKET_ID}`, {
				headers: { Accept: 'application/json', Cookie: session.cookie }
			});
			assert.ok([403, 404].includes(ticketRes.status), `Akses tiket akun lain harus 403/404, dapat ${ticketRes.status}`);

			const ratingRes = await rawRequest(`${FRONTEND_URL}/api/v1/ticket_ratings/${OTHER_TICKET_ID}`, {
				headers: { Accept: 'application/json', Cookie: session.cookie }
			});
			assert.ok([403, 404].includes(ratingRes.status), `Akses rating tiket akun lain harus 403/404, dapat ${ratingRes.status}`);
		} finally {
			await rawRequest(`${FRONTEND_URL}/api/v1/signout`, {
				method: 'DELETE',
				headers: { Cookie: session.cookie, 'X-CSRF-Token': session.csrf }
			});
		}
	});

	it('Server menolak MIME banner tidak valid dengan status 422', async (t) => {
		if (!CUSTOMER_EMAIL || !CUSTOMER_PASSWORD) {
			t.skip('Kredensial QA_CUSTOMER_EMAIL / QA_CUSTOMER_PASSWORD belum diset');
			return;
		}
		const session = await loginSession(CUSTOMER_EMAIL, CUSTOMER_PASSWORD);
		assert.ok([200, 201].includes(session.status), `Login gagal dengan status ${session.status}`);

		try {
			const res = await rawRequest(`${FRONTEND_URL}/api/v1/profile`, {
				method: 'PUT',
				headers: {
					'Content-Type': 'application/json',
					Accept: 'application/json',
					Cookie: session.cookie,
					'X-CSRF-Token': session.csrf
				},
				body: JSON.stringify({
					banner: { mode: 'image', preset: 'default', image: 'data:text/plain;base64,dGVzdA==' }
				})
			});
			assert.ok([400, 422].includes(res.status), `Expected 400/422 untuk MIME banner invalid, got ${res.status}`);
		} finally {
			await rawRequest(`${FRONTEND_URL}/api/v1/signout`, {
				method: 'DELETE',
				headers: { Cookie: session.cookie, 'X-CSRF-Token': session.csrf }
			});
		}
	});

	it('Agent login berhasil dan dapat membaca /api/v1/sla_reports/summary', async (t) => {
		if (!AGENT_EMAIL || !AGENT_PASSWORD) {
			t.skip('Kredensial QA_AGENT_EMAIL / QA_AGENT_PASSWORD belum diset');
			return;
		}
		const session = await loginSession(AGENT_EMAIL, AGENT_PASSWORD);
		assert.ok([200, 201].includes(session.status), `Login Agent gagal dengan status ${session.status}`);

		try {
			const res = await rawRequest(`${FRONTEND_URL}/api/v1/sla_reports/summary`, {
				headers: { Accept: 'application/json', Cookie: session.cookie }
			});
			assert.equal(res.status, 200, `Agent gagal mengakses sla_reports/summary: status ${res.status}`);
		} finally {
			await rawRequest(`${FRONTEND_URL}/api/v1/signout`, {
				method: 'DELETE',
				headers: { Cookie: session.cookie, 'X-CSRF-Token': session.csrf }
			});
		}
	});
});
