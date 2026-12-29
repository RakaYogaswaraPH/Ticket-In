import { spawn } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const FRONTEND_URL = (process.env.UI_FRONTEND_URL || 'http://localhost:3000').replace(/\/$/, '');
const TEST_EMAIL = process.env.UI_TEST_EMAIL || '';
const TEST_PASSWORD = process.env.UI_TEST_PASSWORD || '';
const TEST_TICKET_ID = process.env.UI_TEST_TICKET_ID || '';
const BIDI_PORT = Number(process.env.UI_BIDI_PORT || 9231);

const VIEWPORTS = [
	{ name: 'Mobile Small', width: 360, height: 800, isTouch: true },
	{ name: 'Mobile Standard', width: 390, height: 844, isTouch: true },
	{ name: 'Tablet', width: 768, height: 1024, isTouch: true },
	{ name: 'Desktop', width: 1280, height: 800, isTouch: false },
	{ name: 'Desktop FHD', width: 1920, height: 1080, isTouch: false }
];

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

class BiDiClient {
	constructor(wsUrl) {
		this.wsUrl = wsUrl;
		this.ws = null;
		this.nextId = 1;
		this.pending = new Map();
		this.eventListeners = new Set();
	}

	async connect(timeoutMs = 15000) {
		const deadline = Date.now() + timeoutMs;
		let lastErr = null;
		while (Date.now() < deadline) {
			try {
				await new Promise((resolve, reject) => {
					const ws = new WebSocket(this.wsUrl);
					const onOpen = () => {
						cleanup();
						this.ws = ws;
						resolve();
					};
					const onError = (err) => {
						cleanup();
						try {
							ws.close();
						} catch {
							// ignore
						}
						reject(err);
					};
					const cleanup = () => {
						ws.removeEventListener('open', onOpen);
						ws.removeEventListener('error', onError);
					};
					ws.addEventListener('open', onOpen);
					ws.addEventListener('error', onError);
				});

				this.ws.addEventListener('message', (event) => {
					let msg;
					try {
						msg = JSON.parse(String(event.data));
					} catch {
						return;
					}
					if (msg.id && this.pending.has(msg.id)) {
						const { resolve, reject } = this.pending.get(msg.id);
						this.pending.delete(msg.id);
						if (msg.type === 'error') {
							reject(new Error(`BiDi error (${msg.error}): ${msg.message}`));
						} else {
							resolve(msg.result);
						}
					} else if (msg.type === 'event') {
						for (const listener of this.eventListeners) {
							listener(msg);
						}
					}
				});

				return;
			} catch (err) {
				lastErr = err;
				await sleep(300);
			}
		}
		throw new Error(`Failed to connect to Firefox BiDi at ${this.wsUrl}: ${lastErr?.message || lastErr}`);
	}

	send(method, params = {}) {
		return new Promise((resolve, reject) => {
			const id = this.nextId++;
			this.pending.set(id, { resolve, reject });
			this.ws.send(JSON.stringify({ id, method, params }));
		});
	}

	onEvent(fn) {
		this.eventListeners.add(fn);
		return () => this.eventListeners.delete(fn);
	}

	close() {
		try {
			this.ws?.close();
		} catch {
			// ignore
		}
	}
}

function buildAuditExpression(isTouchViewport) {
	return `(() => {
		const vw = window.innerWidth;
		const vh = window.innerHeight;
		const doc = document.documentElement;
		const body = document.body;

		const isVisible = (el) => {
			if (!el) return false;
			const style = window.getComputedStyle(el);
			if (style.display === 'none' || style.visibility === 'hidden' || parseFloat(style.opacity) === 0) return false;
			const rect = el.getBoundingClientRect();
			return rect.width > 0.5 && rect.height > 0.5;
		};

		const mobileLoginVisible = isVisible(document.getElementById('m-username'));
		const desktopLoginVisible = isVisible(document.getElementById('d-username'));
		const mobileNavVisible = isVisible(document.querySelector('nav[aria-label="Navigasi Mobile"]'));
		const desktopAsideVisible = isVisible(document.querySelector('aside'));

		let layoutDetected = 'unknown';
		if (mobileLoginVisible && !desktopLoginVisible) layoutDetected = 'mobile-login';
		else if (desktopLoginVisible && !mobileLoginVisible) layoutDetected = 'desktop-login';
		else if (mobileLoginVisible && desktopLoginVisible) layoutDetected = 'CONFLICT-both-login';
		else if (mobileNavVisible && !desktopAsideVisible) layoutDetected = 'mobile-shell';
		else if (desktopAsideVisible && !mobileNavVisible) layoutDetected = 'desktop-shell';
		else if (mobileNavVisible && desktopAsideVisible) layoutDetected = 'CONFLICT-both-shell';

		const selector = 'button, a[href], input:not([type="hidden"]), select, textarea';
		const rawEls = Array.from(document.querySelectorAll(selector)).filter((el) => {
			if (!isVisible(el)) return false;
			const r = el.getBoundingClientRect();
			// Skip off-screen closed drawer elements
			if (r.right <= 0 || r.left >= vw * 2) return false;
			return true;
		});

		const smallTouchTargets = [];
		const clippedElements = [];
		const metaList = rawEls.map((el) => {
			const r = el.getBoundingClientRect();
			const label = (
				el.getAttribute('aria-label') ||
				el.getAttribute('title') ||
				el.getAttribute('placeholder') ||
				el.textContent ||
				el.getAttribute('id') ||
				el.tagName
			).replace(/\\s+/g, ' ').trim().slice(0, 48);
			return { el, r, tag: el.tagName.toLowerCase(), label };
		});

		for (const item of metaList) {
			const w = Math.round(item.r.width * 10) / 10;
			const h = Math.round(item.r.height * 10) / 10;
			if (${isTouchViewport ? 'true' : 'false'} && (w < 44 || h < 44)) {
				smallTouchTargets.push({ tag: item.tag, label: item.label, w, h });
			}
			if (item.r.left < -1 || item.r.right > vw + 1) {
				clippedElements.push({
					tag: item.tag,
					label: item.label,
					left: Math.round(item.r.left),
					right: Math.round(item.r.right),
					vw
				});
			}
		}

		const overlaps = [];
		for (let i = 0; i < metaList.length; i++) {
			for (let j = i + 1; j < metaList.length; j++) {
				const a = metaList[i];
				const b = metaList[j];
				if (a.el.contains(b.el) || b.el.contains(a.el)) continue;
				const ox = Math.min(a.r.right, b.r.right) - Math.max(a.r.left, b.r.left);
				const oy = Math.min(a.r.bottom, b.r.bottom) - Math.max(a.r.top, b.r.top);
				if (ox > 2 && oy > 2) {
					// Ignore password visibility icon intentionally overlaid inside password input padding
					const isInputIcon = (a.tag === 'input' && b.tag === 'button') || (b.tag === 'input' && a.tag === 'button');
					overlaps.push({
						a: a.tag + ':' + a.label,
						b: b.tag + ':' + b.label,
						overlapW: Math.round(ox),
						overlapH: Math.round(oy),
						intentionalOverlay: isInputIcon
					});
				}
			}
		}

		const brokenImages = Array.from(document.querySelectorAll('img'))
			.filter((img) => isVisible(img) && img.complete && img.naturalWidth === 0)
			.map((img) => img.getAttribute('src') || img.getAttribute('alt') || 'img');

		const overflowContainers = Array.from(document.querySelectorAll('table, pre'))
			.filter((el) => isVisible(el))
			.map((el) => {
				const r = el.getBoundingClientRect();
				return {
					tag: el.tagName.toLowerCase(),
					width: Math.round(r.width),
					scrollWidth: el.scrollWidth,
					parentOverflowX: window.getComputedStyle(el.parentElement).overflowX
				};
			});

		return JSON.stringify({
			pathname: window.location.pathname,
			vw,
			vh,
			scrollWidth: doc.scrollWidth,
			clientWidth: doc.clientWidth,
			bodyScrollWidth: body ? body.scrollWidth : 0,
			hasHorizontalOverflow: doc.scrollWidth > doc.clientWidth,
			layoutDetected,
			interactiveCount: metaList.length,
			smallTouchTargets,
			clippedElements,
			overlaps,
			brokenImages,
			overflowContainers
		});
	})()`;
}

async function waitForAppReady(client, context, maxWaitMs = 5500) {
	const deadline = Date.now() + maxWaitMs;
	while (Date.now() < deadline) {
		const res = await client.send('script.evaluate', {
			expression: `(() => {
				const preloader = document.querySelector('div.fixed.inset-0.z-\\\\[100\\\\]');
				const hasMainContent = Boolean(
					document.getElementById('m-username') ||
					document.getElementById('d-username') ||
					document.querySelector('nav[aria-label="Navigasi Mobile"]') ||
					document.querySelector('aside')
				);
				return JSON.stringify({ hasPreloader: Boolean(preloader), hasMainContent });
			})()`,
			target: { context },
			awaitPromise: false,
			resultOwnership: 'none'
		});
		const state = JSON.parse(res.result.value);
		if (!state.hasPreloader && state.hasMainContent) {
			await sleep(250);
			return;
		}
		await sleep(250);
	}
}

async function runAudit() {
	const tmpProfile = fs.mkdtempSync(path.join(os.tmpdir(), 'brisk-ui-audit-'));
	const firefox = spawn(
		'firefox',
		['--headless', '--no-remote', '--profile', tmpProfile, '--remote-debugging-port', String(BIDI_PORT), 'about:blank'],
		{ stdio: ['ignore', 'pipe', 'pipe'] }
	);

	let client = null;
	const report = {
		frontendUrl: FRONTEND_URL,
		timestamp: new Date().toISOString(),
		authenticatedRun: Boolean(TEST_EMAIL && TEST_PASSWORD),
		results: []
	};

	try {
		client = new BiDiClient(`ws://127.0.0.1:${BIDI_PORT}/session`);
		await client.connect(15000);
		await client.send('session.new', { capabilities: {} });
		await client.send('session.subscribe', {
			events: ['log.entryAdded', 'network.fetchError', 'network.responseCompleted']
		});

		const tree = await client.send('browsingContext.getTree', {});
		const context = tree.contexts[0].context;

		let consoleErrors = [];
		let failedAssets = [];

		client.onEvent((msg) => {
			if (msg.method === 'log.entryAdded' && msg.params?.level === 'error') {
				consoleErrors.push(String(msg.params.text || msg.params.type || 'console error'));
			} else if (msg.method === 'network.fetchError') {
				failedAssets.push({
					url: msg.params?.request?.url || 'unknown',
					error: msg.params?.errorText || 'fetchError'
				});
			} else if (msg.method === 'network.responseCompleted') {
				const status = msg.params?.response?.status || 0;
				if (status >= 400) {
					failedAssets.push({
						url: msg.params?.request?.url || 'unknown',
						status
					});
				}
			}
		});

		const pages = ['/login'];

		if (TEST_EMAIL && TEST_PASSWORD) {
			await client.send('browsingContext.setViewport', {
				context,
				viewport: { width: 1280, height: 800 },
				devicePixelRatio: 1
			});
			await client.send('browsingContext.navigate', {
				context,
				url: `${FRONTEND_URL}/login`,
				wait: 'complete'
			});
			await waitForAppReady(client, context);

			const loginRes = await client.send('script.evaluate', {
				expression: `(async () => {
					const init = await fetch('/api/v1/signshow?_ts=' + Date.now(), { credentials: 'include' });
					const csrf = init.headers.get('CSRF-TOKEN') || '';
					const res = await fetch('/api/v1/signin', {
						method: 'POST',
						credentials: 'include',
						headers: { 'Content-Type': 'application/json', Accept: 'application/json', 'X-CSRF-Token': csrf },
						body: JSON.stringify({ username: ${JSON.stringify(TEST_EMAIL)}, password: ${JSON.stringify(TEST_PASSWORD)}, remember_me: false })
					});
					return JSON.stringify({ status: res.status });
				})()`,
				target: { context },
				awaitPromise: true,
				resultOwnership: 'none'
			});
			const loginStatus = JSON.parse(loginRes.result.value).status;
			report.loginStatus = loginStatus;
			if (loginStatus === 200 || loginStatus === 201) {
				pages.push('/', '/tickets', '/tickets/new', '/profile', '/mobile', '/mobile/new', '/mobile/profile');
				if (TEST_TICKET_ID) {
					pages.push(`/tickets/${TEST_TICKET_ID}`, `/mobile/tickets/${TEST_TICKET_ID}`);
				}
			}
		}

		for (const pagePath of pages) {
			for (const vp of VIEWPORTS) {
				consoleErrors = [];
				failedAssets = [];

				await client.send('browsingContext.setViewport', {
					context,
					viewport: { width: vp.width, height: vp.height },
					devicePixelRatio: 1
				});

				await client.send('browsingContext.navigate', {
					context,
					url: `${FRONTEND_URL}${pagePath}`,
					wait: 'complete'
				});
				await waitForAppReady(client, context);

				const evalRes = await client.send('script.evaluate', {
					expression: buildAuditExpression(vp.isTouch),
					target: { context },
					awaitPromise: false,
					resultOwnership: 'none'
				});
				const metrics = JSON.parse(evalRes.result.value);

				report.results.push({
					requestedPath: pagePath,
					viewport: vp.name,
					dimensions: `${vp.width}x${vp.height}`,
					...metrics,
					consoleErrors: [...consoleErrors],
					failedAssets: [...failedAssets]
				});
			}
		}

		console.log(JSON.stringify(report, null, 2));
	} finally {
		if (client) client.close();
		firefox.kill('SIGTERM');
		await sleep(300);
		fs.rmSync(tmpProfile, { recursive: true, force: true });
	}
}

runAudit().catch((err) => {
	console.error(err);
	process.exit(1);
});
