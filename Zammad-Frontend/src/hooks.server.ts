type ServerHandle = (input: {
	event: {
		cookies: {
			get: (name: string) => string | undefined;
			set: (
				name: string,
				value: string,
				opts: {
					path: string;
					httpOnly?: boolean;
					sameSite?: 'lax' | 'strict' | 'none';
					secure?: boolean;
					maxAge?: number;
				}
			) => void;
		};
		url: URL;
		locals: App.Locals;
	};
	resolve: (event: unknown) => Promise<Response>;
}) => Promise<Response>;

const SECURITY_HEADERS: Record<string, string> = {
	'X-Frame-Options': 'DENY',
	'X-Content-Type-Options': 'nosniff',
	'Referrer-Policy': 'strict-origin-when-cross-origin',
	'Permissions-Policy': 'camera=(), microphone=(), geolocation=()',
	'X-XSS-Protection': '1; mode=block'
};

/**
 * Security middleware hook:
 * - Validates session cookies on server-rendered requests
 * - Applies HTTP security headers (clickjacking, MIME sniffing, referrer)
 */
export const handle: ServerHandle = async ({ event, resolve }) => {
	const sessionCookie = event.cookies.get('_zammad_session');
	event.locals.hasSessionCookie = Boolean(sessionCookie);

	// Example helper for HttpOnly, Secure, SameSite cookie management
	event.locals.setAuthMarkerCookie = (value: string) => {
		event.cookies.set('brisk_session_marker', value, {
			path: '/',
			httpOnly: true,
			sameSite: 'lax',
			secure: event.url.protocol === 'https:',
			maxAge: 60 * 60 * 12
		});
	};

	const response = await resolve(event);
	for (const [key, value] of Object.entries(SECURITY_HEADERS)) {
		response.headers.set(key, value);
	}
	return response;
};
