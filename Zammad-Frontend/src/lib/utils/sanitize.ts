import DOMPurify from 'isomorphic-dompurify';

/**
 * Sanitizes HTML strings before rendering with {@html ...} or extracting text,
 * preventing stored XSS from email/ticket bodies.
 */
export function sanitizeHtml(dirty: string | null | undefined): string {
	if (!dirty) return '';
	return DOMPurify.sanitize(dirty, {
		USE_PROFILES: { html: true },
		ALLOW_DATA_ATTR: false,
		FORBID_TAGS: ['script', 'style', 'iframe', 'object', 'embed', 'form'],
		FORBID_ATTR: ['onerror', 'onload', 'onclick', 'onmouseover', 'onfocus', 'style']
	});
}
