export interface SettingsMenuItem {
	label: string;
	href: string;
	slug: string;
}

export interface SettingsCategory {
	title: string;
	items: SettingsMenuItem[];
}

export const settingsCategories: SettingsCategory[] = [
	{
		title: 'Manage',
		items: [
			{ label: 'Users', href: '/settings/users', slug: 'users' },
			{ label: 'Groups', href: '/settings/groups', slug: 'groups' },
			{ label: 'Roles', href: '/settings/roles', slug: 'roles' },
			{ label: 'Organizations', href: '/settings/organizations', slug: 'organizations' },
			{ label: 'Overviews', href: '/settings/overviews', slug: 'overviews' },
			{ label: 'Text Modules', href: '/settings/text-modules', slug: 'text-modules' },
			{ label: 'Macros', href: '/settings/macros', slug: 'macros' },
			{ label: 'Tags', href: '/settings/tags', slug: 'tags' },
			{ label: 'Calendars', href: '/settings/calendars', slug: 'calendars' },
			{ label: 'SLAs', href: '/settings/slas', slug: 'slas' },
			{ label: 'Pelayanan', href: '/settings/pelayanan', slug: 'pelayanan' },
			{ label: 'Triggers', href: '/settings/triggers', slug: 'triggers' },
			{ label: 'Public Links', href: '/settings/public-links', slug: 'public-links' },
			{ label: 'Webhooks', href: '/settings/webhooks', slug: 'webhooks' },
			{ label: 'Scheduler', href: '/settings/schedulers', slug: 'schedulers' }
		]
	},
	{
		title: 'Channels',
		items: [
			{ label: 'Email', href: '/settings/email', slug: 'email' },
			{ label: 'Telegram', href: '/settings/telegram', slug: 'telegram' },
			{ label: 'WhatsApp', href: '/settings/whatsapp', slug: 'whatsapp' },
			{ label: 'Web & Form', href: '/settings/web', slug: 'web' }
		]
	},
	{
		title: 'Settings',
		items: [
			{ label: 'Branding', href: '/settings/branding', slug: 'branding' },
			{ label: 'AI Assistant', href: '/settings/ai-assistant', slug: 'ai-assistant' },
			{ label: 'System', href: '/settings/system-settings', slug: 'system-settings' },
			{ label: 'Security', href: '/settings/security', slug: 'security' },
			{ label: 'Ticket', href: '/settings/ticket-settings', slug: 'ticket-settings' }
		]
	},
	{
		title: 'System',
		items: [
			{ label: 'API & Tokens', href: '/settings/api', slug: 'api' },
			{ label: 'Maintenance', href: '/settings/maintenance', slug: 'maintenance' },
			{ label: 'Monitoring', href: '/settings/monitoring', slug: 'monitoring' },
			{ label: 'Sessions', href: '/settings/sessions', slug: 'sessions' },
			{ label: 'Version', href: '/settings/version', slug: 'version' }
		]
	}
];
