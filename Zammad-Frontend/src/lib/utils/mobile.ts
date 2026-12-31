const DESKTOP_MODE_KEY = 'brisk_force_desktop';

export function isMobileViewport(): boolean {
	if (typeof window === 'undefined') return false;
	return window.matchMedia('(max-width: 767px)').matches || window.innerWidth < 768;
}

export function isMobileDevice(): boolean {
	if (typeof window === 'undefined') return false;
	const ua = navigator.userAgent || '';
	// Do not force iPad/large tablets into minimalist phone UI
	const isIpad = /iPad/i.test(ua) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
	if (isIpad) return window.innerWidth < 768;
	const phoneUa = /Android.*Mobile|webOS|iPhone|iPod|BlackBerry|IEMobile|Opera Mini/i.test(ua);
	return phoneUa || isMobileViewport();
}

export function subscribeMobileChange(callback: (isMobile: boolean) => void): () => void {
	if (typeof window === 'undefined') return () => {};
	const mql = window.matchMedia('(max-width: 767px)');
	const notify = () => callback(isMobileDevice());
	notify();
	mql.addEventListener('change', notify);
	window.addEventListener('resize', notify);
	return () => {
		mql.removeEventListener('change', notify);
		window.removeEventListener('resize', notify);
	};
}

export function isDesktopModeForced(): boolean {
	if (typeof sessionStorage === 'undefined') return false;
	return sessionStorage.getItem(DESKTOP_MODE_KEY) === '1';
}

export function setDesktopModeForced(forced: boolean): void {
	if (typeof sessionStorage === 'undefined') return;
	if (forced) {
		sessionStorage.setItem(DESKTOP_MODE_KEY, '1');
	} else {
		sessionStorage.removeItem(DESKTOP_MODE_KEY);
	}
}
