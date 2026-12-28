import {
	abortInFlightGetRequests,
	api,
	ApiError,
	clearCsrfToken,
	refreshCsrfToken,
	setUnauthorizedHandler
} from '#lib/api/client.js';
import { branding } from '#lib/stores/branding.svelte.js';
import type { UserRole, ZammadRole, ZammadSignshowResponse, ZammadUser } from '#lib/types/zammad.js';

function resolveRoles(user: ZammadUser | null, roleMap: Record<string, ZammadRole>): UserRole[] {
	if (!user) return [];

	const resolved = new Set<UserRole>();
	for (const roleId of user.role_ids ?? []) {
		const role = roleMap[String(roleId)];
		const name = role?.name?.toLowerCase();
		if (name === 'admin') resolved.add('admin');
		else if (name === 'agent') resolved.add('agent');
		else if (name === 'customer') resolved.add('customer');
	}

	// Fallback to Zammad default role IDs if assets.Role is absent
	if (resolved.size === 0) {
		if (user.role_ids?.includes(1)) resolved.add('admin');
		if (user.role_ids?.includes(2)) resolved.add('agent');
		if (user.role_ids?.includes(3)) resolved.add('customer');
	}

	return Array.from(resolved);
}

class AuthState {
	user = $state<ZammadUser | null>(null);
	roles = $state<UserRole[]>([]);
	usersOverviewPerm = $state(false);
	loading = $state(false);
	initialized = $state(false);
	error = $state<string | null>(null);
	signingInTransition = $state(false);
	signingOutTransition = $state(false);

	private verifyingLostSession = false;
	private authChannel: BroadcastChannel | null = null;

	constructor() {
		setUnauthorizedHandler(() => {
			void this.verifyOrClearSession();
		});

		if (typeof window !== 'undefined' && 'BroadcastChannel' in window) {
			try {
				this.authChannel = new BroadcastChannel('brisk_auth_sync');
				this.authChannel.onmessage = (event) => {
					if (event.data?.type === 'LOGOUT') {
						abortInFlightGetRequests();
						clearCsrfToken();
						this.user = null;
						this.roles = [];
						this.usersOverviewPerm = false;
						this.error = null;
					}
				};
			} catch {
				this.authChannel = null;
			}
		}
	}

	async verifyOrClearSession(): Promise<void> {
		if (!this.user || this.verifyingLostSession) return;
		this.verifyingLostSession = true;
		try {
			const res = await api.get<ZammadSignshowResponse>(`/api/v1/signshow?_ts=${Date.now()}`);
			const userId = res?.session?.id;
			if (!userId || res?.error || !res?.assets?.User?.[String(userId)]) {
				abortInFlightGetRequests();
				clearCsrfToken();
				this.user = null;
				this.roles = [];
			}
		} catch {
			abortInFlightGetRequests();
			clearCsrfToken();
			this.user = null;
			this.roles = [];
		} finally {
			this.verifyingLostSession = false;
		}
	}

	isAuthenticated = $derived(this.user !== null);
	isAdmin = $derived(this.roles.includes('admin'));
	isAgent = $derived(this.roles.includes('agent') || this.roles.includes('admin'));
	isCustomer = $derived(this.roles.includes('customer') && !this.isAgent);
	canViewUsersOverview = $derived(this.isAdmin || this.usersOverviewPerm);

	primaryRole = $derived.by<UserRole | null>(() => {
		if (this.isAdmin) return 'admin';
		if (this.roles.includes('agent')) return 'agent';
		if (this.roles.includes('customer')) return 'customer';
		return null;
	});

	displayName = $derived.by(() => {
		if (!this.user) return '';
		const full = [this.user.firstname, this.user.lastname].filter(Boolean).join(' ').trim();
		return this.user.fullname || full || this.user.login || this.user.email;
	});

	private applySessionResponse(res: ZammadSignshowResponse): void {
		if (res?.config) {
			branding.hydrateFromFrontendConfig(res.config);
		}

		const userId = res?.session?.id;
		if (!userId || res?.error || !res?.assets?.User?.[String(userId)]) {
			this.user = null;
			this.roles = [];
			return;
		}

		const currentUser = res.assets.User[String(userId)];
		this.user = currentUser;
		this.roles = resolveRoles(currentUser, res.assets.Role ?? {});
	}

	async checkSession(): Promise<boolean> {
		this.loading = true;
		this.error = null;
		try {
			const res = await api.get<ZammadSignshowResponse>(`/api/v1/signshow?_ts=${Date.now()}`);
			this.applySessionResponse(res);
			return this.user !== null;
		} catch (err) {
			this.user = null;
			this.roles = [];
			if (err instanceof ApiError && err.status !== 401) {
				this.error = err.message;
			}
			return false;
		} finally {
			this.loading = false;
			this.initialized = true;
		}
	}

	private getFingerprint(): string {
		const key = 'zammad_device_fingerprint';
		if (typeof localStorage !== 'undefined') {
			let fp = localStorage.getItem(key);
			if (!fp) {
				fp =
					typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function'
						? crypto.randomUUID()
						: `web-${Date.now()}-${Math.random().toString(36).slice(2, 10)}`;
				localStorage.setItem(key, fp);
			}
			return fp;
		}
		return 'zammad-sveltekit-web';
	}

	async login(username: string, password: string, rememberMe = false): Promise<boolean> {
		this.loading = true;
		this.error = null;
		try {
			// Always ensure a fresh uncached CSRF token + clean anonymous session before signing in
			await refreshCsrfToken();

			const res = await api.post<ZammadSignshowResponse>('/api/v1/signin', {
				username,
				password,
				remember_me: rememberMe,
				fingerprint: this.getFingerprint()
			});

			if (res.two_factor_required) {
				this.error = 'Akun ini memerlukan verifikasi Two-Factor Authentication (2FA).';
				return false;
			}

			this.applySessionResponse(res);
			if (!this.user) {
				return await this.checkSession();
			}
			this.initialized = true;
			return true;
		} catch (err) {
			clearCsrfToken();
			this.user = null;
			this.roles = [];
			this.error = err instanceof ApiError ? err.message : 'Gagal masuk ke sistem.';
			return false;
		} finally {
			this.loading = false;
		}
	}

	async logout(): Promise<void> {
		this.loading = true;
		this.signingOutTransition = true;
		this.error = null;
		// Cancel in-flight GET polls immediately so no background poll touches the session
		abortInFlightGetRequests();
		this.authChannel?.postMessage({ type: 'LOGOUT' });

		const minBeat = new Promise<void>((resolve) => setTimeout(resolve, 160));
		try {
			await Promise.all([api.delete('/api/v1/signout').catch(() => {}), minBeat]);
		} finally {
			clearCsrfToken();
			this.user = null;
			this.roles = [];
			this.loading = false;
			// Prime a fresh anonymous CSRF token in background for immediate re-login
			void refreshCsrfToken().catch(() => {});
		}
	}

	completeSignOutTransition(): void {
		this.signingOutTransition = false;
	}
}

export const auth = new AuthState();
