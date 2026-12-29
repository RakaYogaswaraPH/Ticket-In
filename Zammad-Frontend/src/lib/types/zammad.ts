export type UserRole = 'admin' | 'agent' | 'customer';

export interface ZammadUser {
	id: number;
	login: string;
	firstname: string;
	lastname: string;
	fullname?: string;
	email: string;
	image?: string | null;
	role_ids: number[];
	group_ids?: Record<string, string[]>;
	active: boolean;
	phone?: string | null;
	mobile?: string | null;
	department?: string | null;
	average_rating?: number;
	total_ratings?: number;
}

export interface ZammadRole {
	id: number;
	name: string;
	active: boolean;
}

export interface ZammadSignshowResponse {
	session?: {
		id: number;
	};
	assets?: {
		User?: Record<string, ZammadUser>;
		Role?: Record<string, ZammadRole>;
	};
	error?: string;
	config?: Record<string, unknown>;
	two_factor_required?: {
		default_two_factor_authentication_method: string;
		available_two_factor_authentication_methods: string[];
	};
}

export interface TicketOpenCountResponse {
	open_count: number;
	total_count: number;
	agent_rating: number;
	agent_total_reviews: number;
	agent_name?: string;
	min_duration_min: number | null;
	max_duration_min: number | null;
	min_duration_human: string;
	max_duration_human: string;
}

export interface ActivityStreamItem {
	id: number;
	o_id: number;
	object?: string;
	type?: string;
	created_at?: string;
	created_by?: string;
	group?: string;
	permission?: string;
	title?: string;
}

export interface SlaSummary {
	total_closed: number;
	average_duration_min: number;
	average_duration_human: string;
	min_duration_min: number;
	min_duration_human: string;
	max_duration_min: number;
	max_duration_human: string;
	under_1_hour_count: number;
	under_24_hours_count: number;
	within_target_count?: number;
	target_minutes?: number;
	target_label?: string;
	sla_compliance_rate: number;
}

export type SopBarColor = 'primary' | 'emerald' | 'teal' | 'blue' | 'amber' | 'orange' | 'rose';

export interface SopCategory {
	label: string;
	max_minutes: number | null;
	color: SopBarColor;
}

export interface SopConfig {
	target_minutes: number;
	target_label: string;
	categories: SopCategory[];
}

export interface SlaDistributionItem {
	label: string;
	max_minutes: number | null;
	color: SopBarColor;
	count: number;
}

export interface SlaChartData {
	daily_trend: {
		labels: string[];
		avg_hours: number[];
		avg_minutes: number[];
		counts: number[];
	};
	distribution: Record<string, number>;
	distribution_items?: SlaDistributionItem[];
	by_group: Array<{
		id: number;
		name: string;
		avg_hours: number;
		avg_human: string;
		count: number;
	}>;
	by_priority: Array<{
		id: number;
		name: string;
		avg_hours: number;
		avg_human: string;
		count: number;
	}>;
}

export interface SlaTicketRow {
	id: number;
	number: string;
	title: string;
	customer_name: string;
	owner_name: string;
	group_name: string;
	priority_name: string;
	created_at: string;
	close_at: string;
	duration_min: number;
	duration_human: string;
	first_response_min: number | null;
	first_response_human: string;
}

export interface SlaTicketsResponse {
	total_count: number;
	page: number;
	per_page: number;
	total_pages: number;
	tickets: SlaTicketRow[];
}

export interface SlaFiltersMeta {
	groups: Array<{ id: number; name: string }>;
	priorities: Array<{ id: number; name: string }>;
}

export interface AgentRatingReview {
	id: number;
	rating: number;
	comment: string;
	created_at: string;
	ticket_id: number;
	ticket_number: string | number;
	ticket_title: string;
	customer_name: string;
	customer_initial: string;
}

export interface AgentRatingSummary {
	is_agent: boolean;
	id: number;
	fullname: string;
	firstname?: string;
	lastname?: string;
	email?: string;
	role_name?: string;
	average_rating: number;
	total_ratings: number;
	distribution: Record<string, number>;
	reviews: AgentRatingReview[];
	message?: string;
}

export interface TicketRatingDetail {
	ticket_id: number;
	ticket_number: string;
	is_closed: boolean;
	has_rated: boolean;
	can_rate: boolean;
	participating_agents: Array<{
		id: number;
		firstname: string;
		lastname: string;
		fullname: string;
		email: string;
		average_rating: number;
		total_ratings: number;
	}>;
	existing_ratings: Record<
		string,
		{
			rating: number;
			comment: string | null;
			created_at_formatted: string;
			agent_id: number;
			agent_name: string;
		}
	>;
}

export interface ZammadTicket {
	id: number;
	number: string;
	title: string;
	state_id: number;
	state?: string;
	priority_id: number;
	priority?: string;
	group_id: number;
	group?: string;
	customer_id: number;
	customer?: string;
	owner_id: number;
	owner?: string;
	updated_by?: string;
	handled_by?: string;
	handled_by_name?: string;
	created_at: string;
	updated_at: string;
	close_at?: string | null;
}

export interface ZammadArticleAttachment {
	id: number;
	filename: string;
	size?: string | number;
	preferences?: {
		'Content-Type'?: string;
		'Mime-Type'?: string;
		'content-type'?: string;
		'mime-type'?: string;
	};
}

export interface ZammadTicketArticle {
	id: number;
	ticket_id: number;
	from?: string | null;
	to?: string | null;
	subject?: string | null;
	body: string;
	content_type: string;
	internal: boolean;
	type?: string;
	sender?: string;
	created_by?: string;
	created_by_id?: number;
	created_at: string;
	attachments?: ZammadArticleAttachment[];
}

export interface ZammadLookupItem {
	id: number;
	name: string;
	active?: boolean;
}

export interface TicketSlaDetail {
	ticket_id: number;
	number: string;
	title: string;
	is_closed: boolean;
	state: string;
	state_human: string;
	created_at: string;
	close_at: string;
	duration_min: number;
	duration_human: string;
	first_response_min: number | null;
	first_response_human: string | null;
}
