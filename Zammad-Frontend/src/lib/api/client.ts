export class ApiError extends Error {
	status: number;
	details: unknown;

	constructor(message: string, status: number, details?: unknown) {
		super(message);
		this.name = 'ApiError';
		this.status = status;
		this.details = details;
	}
}

let csrfToken: string | null = null;
const inFlightGetControllers = new Set<AbortController>();
let unauthorizedHandler: (() => void) | null = null;

export function setUnauthorizedHandler(handler: () => void): void {
	unauthorizedHandler = handler;
}

export function clearCsrfToken(): void {
	csrfToken = null;
}

/**
 * Aborts all in-flight GET requests (e.g. background polling) prior to signout
 * so a late-finishing poll cannot re-save a destroyed Rails session in PostgreSQL.
 */
export function abortInFlightGetRequests(): void {
	for (const controller of inFlightGetControllers) {
		controller.abort();
	}
	inFlightGetControllers.clear();
}

export async function refreshCsrfToken(): Promise<void> {
	csrfToken = null;
	await ensureCsrfToken();
}

async function ensureCsrfToken(): Promise<void> {
	if (csrfToken) return;

	const res = await fetch(`/api/v1/signshow?_ts=${Date.now()}`, {
		method: 'GET',
		credentials: 'include',
		cache: 'no-store',
		headers: {
			Accept: 'application/json',
			'Cache-Control': 'no-cache, no-store, must-revalidate',
			Pragma: 'no-cache'
		}
	});

	const token = res.headers.get('CSRF-TOKEN');
	if (token) {
		csrfToken = token;
	}
}

export interface ApiRequestOptions extends Omit<RequestInit, 'body'> {
	body?: unknown;
	skipCsrf?: boolean;
}

export async function apiFetch<T>(
	path: string,
	options: ApiRequestOptions = {},
	_retriedCsrf = false
): Promise<T> {
	const method = (options.method ?? 'GET').toUpperCase();
	const isMutating = !['GET', 'HEAD', 'OPTIONS'].includes(method);

	if (isMutating && !options.skipCsrf) {
		await ensureCsrfToken();
	}

	const headers = new Headers(options.headers);
	headers.set('Accept', 'application/json');
	headers.set('Cache-Control', 'no-cache, no-store, must-revalidate');

	let bodyPayload: BodyInit | undefined;
	if (options.body !== undefined) {
		if (options.body instanceof FormData || typeof options.body === 'string') {
			bodyPayload = options.body;
		} else {
			headers.set('Content-Type', 'application/json');
			bodyPayload = JSON.stringify(options.body);
		}
	}

	if (isMutating && csrfToken && !headers.has('X-CSRF-Token')) {
		headers.set('X-CSRF-Token', csrfToken);
	}

	let controller: AbortController | null = null;
	let signal = options.signal;
	if (!isMutating && !signal) {
		controller = new AbortController();
		signal = controller.signal;
		inFlightGetControllers.add(controller);
	}

	let response: Response;
	try {
		response = await fetch(path, {
			...options,
			method,
			headers,
			body: bodyPayload,
			signal,
			cache: 'no-store',
			credentials: 'include'
		});
	} finally {
		if (controller) {
			inFlightGetControllers.delete(controller);
		}
	}

	const nextCsrf = response.headers.get('CSRF-TOKEN');
	if (nextCsrf) {
		csrfToken = nextCsrf;
	}

	const contentType = response.headers.get('content-type') ?? '';
	const isJson = contentType.includes('application/json');
	const data = isJson
		? await response.json().catch(() => null)
		: await response.text().catch(() => null);

	if (!response.ok) {
		const message =
			(data && typeof data === 'object' && ('error_human' in data || 'error' in data)
				? String(
						(data as Record<string, unknown>).error_human ??
							(data as Record<string, unknown>).error
					)
				: null) || `Request gagal (${response.status})`;

		if (
			isMutating &&
			!_retriedCsrf &&
			!options.skipCsrf &&
			message.toLowerCase().includes('csrf')
		) {
			clearCsrfToken();
			return apiFetch<T>(path, options, true);
		}

		const rawError =
			data && typeof data === 'object' && 'error' in data
				? String((data as Record<string, unknown>).error ?? '')
				: '';
		const isAuthEndpoint =
			path.startsWith('/api/v1/signin') ||
			path.startsWith('/api/v1/signshow') ||
			path.startsWith('/api/v1/signout');

		if (
			!isAuthEndpoint &&
			(response.status === 401 ||
				(response.status === 403 && /authentication required|no valid session/i.test(rawError)))
		) {
			unauthorizedHandler?.();
		}

		throw new ApiError(message, response.status, data);
	}

	return data as T;
}

export const api = {
	get: <T>(path: string, options?: ApiRequestOptions) =>
		apiFetch<T>(path, { ...options, method: 'GET' }),
	post: <T>(path: string, body?: unknown, options?: ApiRequestOptions) =>
		apiFetch<T>(path, { ...options, method: 'POST', body }),
	put: <T>(path: string, body?: unknown, options?: ApiRequestOptions) =>
		apiFetch<T>(path, { ...options, method: 'PUT', body }),
	patch: <T>(path: string, body?: unknown, options?: ApiRequestOptions) =>
		apiFetch<T>(path, { ...options, method: 'PATCH', body }),
	delete: <T>(path: string, options?: ApiRequestOptions) =>
		apiFetch<T>(path, { ...options, method: 'DELETE' })
};
