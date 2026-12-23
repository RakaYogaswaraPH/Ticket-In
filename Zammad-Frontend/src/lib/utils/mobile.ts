const DESKTOP_MODE_KEY = 'brisk_force_desktop';

export function isMobileDevice(): boolean {
	if (typeof window === 'undefined') return false;
	const ua = navigator.userAgent || '';
	const mobileUa = /Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(ua);
	return mobileUa || window.innerWidth < 768;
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
