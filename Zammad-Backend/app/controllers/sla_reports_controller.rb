# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class SlaReportsController < ApplicationController
  prepend_before_action :authentication_check
  before_action :authorize_staff!, except: [:ticket_sla]
  before_action :authorize_admin!, only: %i[update_sop_config reset_sop_config]

  DEFAULT_SOP_CONFIG = {
    'target_minutes' => 1440,
    'categories'     => [
      { 'label' => '< 1 Jam',     'max_minutes' => 60,   'color' => 'emerald' },
      { 'label' => '1 - 4 Jam',   'max_minutes' => 240,  'color' => 'teal' },
      { 'label' => '4 - 24 Jam',  'max_minutes' => 1440, 'color' => 'amber' },
      { 'label' => '1 - 3 Hari',  'max_minutes' => 4320, 'color' => 'orange' },
      { 'label' => '> 3 Hari',    'max_minutes' => nil,  'color' => 'rose' }
    ]
  }.freeze

  ALLOWED_SOP_COLORS = %w[primary emerald teal blue amber orange rose].freeze

  # GET /api/v1/sla_reports/sop_config
  def show_sop_config
    response.headers['Cache-Control'] = 'no-store'
    render json: sop_response_payload(current_sop_config), status: :ok
  end

  # PUT /api/v1/sla_reports/sop_config
  def update_sop_config
    ensure_sop_setting_record!

    target_min = params[:target_minutes].to_i
    if target_min < 1 || target_min > 525_600
      return render json: { error: 'Target waktu pelayanan harus antara 1 menit hingga 365 hari.' }, status: :unprocessable_entity
    end

    raw_cats = params[:categories]
    unless raw_cats.is_a?(Array) && raw_cats.length >= 1 && raw_cats.length <= 5
      return render json: { error: 'Jumlah kategori harus antara 1 sampai 5 kategori.' }, status: :unprocessable_entity
    end

    parsed_cats = []
    seen_bounds = {}
    unbounded_seen = false

    raw_cats.each_with_index do |raw, idx|
      item = raw.is_a?(ActionController::Parameters) ? raw.to_unsafe_h : (raw.is_a?(Hash) ? raw : {})
      label = (item['label'] || item[:label]).to_s.strip[0, 60]
      if label.blank?
        return render json: { error: "Label kategori ke-#{idx + 1} tidak boleh kosong." }, status: :unprocessable_entity
      end

      color = (item['color'] || item[:color]).to_s.strip
      color = 'primary' unless ALLOWED_SOP_COLORS.include?(color)

      raw_max = item.key?('max_minutes') ? item['max_minutes'] : item[:max_minutes]
      if raw_max.nil? || raw_max.to_s.strip == ''
        if unbounded_seen
          return render json: { error: 'Hanya boleh ada 1 kategori tanpa batas atas (di atas batas sebelumnya).' }, status: :unprocessable_entity
        end
        unbounded_seen = true
        parsed_cats << { 'label' => label, 'max_minutes' => nil, 'color' => color }
      else
        max_min = raw_max.to_i
        if max_min < 1 || max_min > 525_600
          return render json: { error: "Batas waktu kategori \"#{label}\" tidak valid." }, status: :unprocessable_entity
        end
        if seen_bounds[max_min]
          return render json: { error: "Terdapat batas waktu duplikat (#{format_duration(max_min)}). Setiap kategori harus memiliki batas berbeda." }, status: :unprocessable_entity
        end
        seen_bounds[max_min] = true
        parsed_cats << { 'label' => label, 'max_minutes' => max_min, 'color' => color }
      end
    end

    bounded = parsed_cats.select { |c| c['max_minutes'].present? }.sort_by { |c| c['max_minutes'] }
    unbounded = parsed_cats.select { |c| c['max_minutes'].nil? }
    final_cats = bounded + unbounded

    cfg = {
      'target_minutes' => target_min,
      'categories'     => final_cats
    }
    save_sop_config!(cfg)

    render json: sop_response_payload(cfg), status: :ok
  rescue => e
    Rails.logger.error("[SlaReportsController#update_sop_config] #{e.class}: #{e.message}")
    render json: { error: 'Gagal menyimpan konfigurasi SOP pelayanan.' }, status: :unprocessable_entity
  end

  # POST /api/v1/sla_reports/sop_config/reset
  def reset_sop_config
    ensure_sop_setting_record!
    cfg = DEFAULT_SOP_CONFIG.deep_dup
    save_sop_config!(cfg)
    render json: sop_response_payload(cfg), status: :ok
  rescue => e
    Rails.logger.error("[SlaReportsController#reset_sop_config] #{e.class}: #{e.message}")
    render json: { error: 'Gagal mereset konfigurasi SOP pelayanan.' }, status: :unprocessable_entity
  end

  # GET /api/v1/sla_reports/summary
  def summary
    cfg = current_sop_config
    target_min = cfg['target_minutes'].to_i
    scope = filtered_closed_tickets

    raw_stats = scope.pick(
      Arel.sql('COUNT(tickets.id)'),
      Arel.sql('AVG(tickets.close_in_min)'),
      Arel.sql('MIN(tickets.close_in_min)'),
      Arel.sql('MAX(tickets.close_in_min)'),
      Arel.sql('COUNT(*) FILTER (WHERE tickets.close_in_min <= 60)'),
      Arel.sql("COUNT(*) FILTER (WHERE tickets.close_in_min <= #{target_min})")
    )

    count = raw_stats ? raw_stats[0].to_i : 0
    if count.zero?
      return render json: {
        total_closed: 0,
        average_duration_min: 0,
        average_duration_human: '0 menit',
        min_duration_min: 0,
        min_duration_human: '0 menit',
        max_duration_min: 0,
        max_duration_human: '0 menit',
        under_1_hour_count: 0,
        under_24_hours_count: 0,
        within_target_count: 0,
        target_minutes: target_min,
        target_label: format_target_label(target_min),
        sla_compliance_rate: 0
      }, status: :ok
    end

    avg_min = raw_stats[1].to_f.round(1)
    min_min = raw_stats[2].to_i
    max_min = raw_stats[3].to_i
    under_1h = raw_stats[4].to_i
    within_target = raw_stats[5].to_i
    compliance = ((within_target.to_f / count) * 100).round(1)

    render json: {
      total_closed: count,
      average_duration_min: avg_min,
      average_duration_human: format_duration(avg_min),
      min_duration_min: min_min,
      min_duration_human: format_duration(min_min),
      max_duration_min: max_min,
      max_duration_human: format_duration(max_min),
      under_1_hour_count: under_1h,
      under_24_hours_count: within_target,
      within_target_count: within_target,
      target_minutes: target_min,
      target_label: format_target_label(target_min),
      sla_compliance_rate: compliance
    }, status: :ok
  end

  # GET /api/v1/sla_reports/chart_data
  def chart_data
    scope = filtered_closed_tickets

    # 1. Daily Trend: Group by DATE(tickets.close_at) in local timezone
    tz_sql = ActiveRecord::Base.connection.quote(app_timezone)
    date_expr = "DATE(tickets.close_at AT TIME ZONE 'UTC' AT TIME ZONE #{tz_sql})"
    daily_stats = scope.where.not(tickets: { close_at: nil })
                       .group(Arel.sql(date_expr))
                       .order(Arel.sql("#{date_expr} ASC"))
                       .pluck(Arel.sql(date_expr), Arel.sql('AVG(tickets.close_in_min)'), Arel.sql('COUNT(tickets.id)'))

    daily_labels = []
    daily_avg_hours = []
    daily_avg_minutes = []
    daily_counts = []

    daily_stats.each do |date, avg_min, count|
      d_str = date.is_a?(Date) ? date.strftime('%d %b') : date.to_s
      daily_labels << d_str
      daily_avg_hours << (avg_min.to_f / 60.0).round(2)
      daily_avg_minutes << avg_min.to_f.round(1)
      daily_counts << count
    end

    # 2. Distribution Buckets (Dynamic from brisk_sop_categories setting)
    cfg = current_sop_config
    categories = cfg['categories']
    sql_parts = []
    prev_max = nil

    categories.each do |cat|
      max_min = cat['max_minutes']
      cond = if max_min.nil?
               prev_max ? "tickets.close_in_min >= #{prev_max.to_i}" : 'tickets.close_in_min IS NOT NULL'
             elsif prev_max.nil?
               "tickets.close_in_min < #{max_min.to_i}"
             else
               "tickets.close_in_min >= #{prev_max.to_i} AND tickets.close_in_min < #{max_min.to_i}"
             end
      sql_parts << Arel.sql("COUNT(*) FILTER (WHERE #{cond})")
      prev_max = max_min if max_min.present?
    end

    dist_stats = sql_parts.any? ? scope.pick(*sql_parts) : []
    dist_stats = [dist_stats] unless dist_stats.is_a?(Array)

    buckets = {}
    distribution_items = []
    categories.each_with_index do |cat, idx|
      cnt = (dist_stats && dist_stats[idx]).to_i
      buckets[cat['label']] = cnt
      distribution_items << {
        label: cat['label'],
        max_minutes: cat['max_minutes'],
        color: cat['color'] || 'primary',
        count: cnt
      }
    end

    # 3. By Group
    group_stats = scope.joins(:group)
                       .group('groups.id, groups.name')
                       .order('COUNT(tickets.id) DESC')
                       .pluck('groups.id', 'groups.name', Arel.sql('AVG(tickets.close_in_min)'), Arel.sql('COUNT(tickets.id)'))

    by_group = group_stats.map do |gid, gname, avg_min, count|
      {
        id: gid,
        name: gname,
        avg_hours: (avg_min.to_f / 60.0).round(2),
        avg_human: format_duration(avg_min),
        count: count
      }
    end

    # 4. By Priority
    priority_stats = scope.joins(:priority)
                          .group('ticket_priorities.id, ticket_priorities.name')
                          .order('ticket_priorities.id ASC')
                          .pluck('ticket_priorities.id', 'ticket_priorities.name', Arel.sql('AVG(tickets.close_in_min)'), Arel.sql('COUNT(tickets.id)'))

    by_priority = priority_stats.map do |pid, pname, avg_min, count|
      {
        id: pid,
        name: pname,
        avg_hours: (avg_min.to_f / 60.0).round(2),
        avg_human: format_duration(avg_min),
        count: count
      }
    end

    render json: {
      daily_trend: {
        labels: daily_labels,
        avg_hours: daily_avg_hours,
        avg_minutes: daily_avg_minutes,
        counts: daily_counts
      },
      distribution: buckets,
      distribution_items: distribution_items,
      by_group: by_group,
      by_priority: by_priority
    }, status: :ok
  end

  # GET /api/v1/sla_reports/tickets
  def tickets
    scope = filtered_closed_tickets

    # Search keyword filter (escape LIKE wildcards)
    if params[:query].present?
      raw_q = params[:query].to_s.strip
      escaped_q = defined?(SqlHelper) ? SqlHelper.quote_like(raw_q) : raw_q.gsub(/[\\%_]/) { |m| "\\#{m}" }
      q = "%#{escaped_q}%"
      scope = scope.where('tickets.number ILIKE ? OR tickets.title ILIKE ?', q, q)
    end

    page = [params[:page].to_i, 1].max
    per_page = 20
    total_count = scope.count

    tickets_page = scope.includes(:customer, :owner, :group, :priority)
                        .order(close_at: :desc)
                        .offset((page - 1) * per_page)
                        .limit(per_page)

    data = tickets_page.map do |t|
      eff_close = t.last_close_at || t.close_at || t.updated_at
      mins = t.close_in_min || [((eff_close - t.created_at) / 60).round, 0].max

      handler = (t.owner if t.owner_id.present? && t.owner_id != 1) || (t.respond_to?(:resolved_handler_user) ? t.resolved_handler_user : nil)
      owner_display = if handler
                        handler.login.presence || handler.fullname.presence || handler.firstname.presence || '-'
                      else
                        '-'
                      end

      {
        id: t.id,
        number: t.number,
        title: t.title,
        customer_name: t.customer ? (t.customer.fullname.presence || t.customer.firstname.presence || 'Customer') : '-',
        owner_name: owner_display,
        group_name: t.group&.name || '-',
        priority_name: t.priority&.name || 'Normal',
        created_at: format_time(t.created_at),
        close_at: format_time(eff_close),
        duration_min: mins,
        duration_human: format_duration(mins),
        first_response_min: t.first_response_in_min,
        first_response_human: t.first_response_in_min ? format_duration(t.first_response_in_min) : '-'
      }
    end

    render json: {
      total_count: total_count,
      page: page,
      per_page: per_page,
      total_pages: (total_count.to_f / per_page).ceil,
      tickets: data
    }, status: :ok
  end

  # GET /api/v1/sla_reports/filters_meta
  def filters_meta
    groups = Group.where(active: true).order(:name).pluck(:id, :name).map { |id, name| { id: id, name: name } }
    priorities = Ticket::Priority.where(active: true).order(:id).pluck(:id, :name).map { |id, name| { id: id, name: name } }

    render json: {
      groups: groups,
      priorities: priorities
    }, status: :ok
  end

  # GET /api/v1/sla_reports/ticket_sla/:id
  def ticket_sla
    ticket = Ticket.find_by(id: params[:id])
    return render json: { error: 'Tiket tidak ditemukan' }, status: :not_found unless ticket

    # Allow staff only (Admin/Agent) - NOT customer
    is_staff = current_user.roles.where(name: ['Admin', 'Agent']).any? ||
               (current_user.respond_to?(:permissions?) && (current_user.permissions?('ticket.agent') || current_user.permissions?('admin') || current_user.permissions?('report')))

    return render json: { error: 'Akses ditolak' }, status: :forbidden unless is_staff

    authorize!(ticket, :show?)

    is_closed = (ticket.state.name == 'closed')
    eff_close = ticket.last_close_at || ticket.close_at || (is_closed ? ticket.updated_at : nil)

    now = Time.zone.now
    mins = if is_closed
             ticket.close_in_min || [((eff_close - ticket.created_at) / 60).round, 0].max
           else
             [((now - ticket.created_at) / 60).round, 0].max
           end

    render json: {
      ticket_id: ticket.id,
      number: ticket.number,
      title: ticket.title,
      is_closed: is_closed,
      state: ticket.state.name,
      state_human: is_closed ? 'Ditutup / Selesai' : 'Sedang Diproses',
      created_at: format_time(ticket.created_at),
      created_at_iso: ticket.created_at.in_time_zone(app_timezone).iso8601,
      created_at_ms: (ticket.created_at.to_f * 1000).to_i,
      close_at: format_time(eff_close),
      close_at_iso: eff_close ? eff_close.in_time_zone(app_timezone).iso8601 : nil,
      close_at_ms: eff_close ? (eff_close.to_f * 1000).to_i : nil,
      server_now_ms: (now.to_f * 1000).to_i,
      duration_min: mins,
      duration_human: format_duration(mins),
      first_response_min: ticket.first_response_in_min,
      first_response_human: ticket.first_response_in_min ? format_duration(ticket.first_response_in_min) : nil
    }, status: :ok
  end

  private

  def ensure_sop_setting_record!
    return if Setting.exists?(name: 'brisk_sop_categories')

    s = Setting.new(
      title:         'Service Time SOP Categories',
      name:          'brisk_sop_categories',
      area:          'Custom::ServiceTime',
      description:   'Configurable SOP duration target and categories for Service Time reports.',
      options:       {},
      state_initial: { value: DEFAULT_SOP_CONFIG },
      state_current: { value: DEFAULT_SOP_CONFIG },
      preferences:   { permission: ['admin'] },
      frontend:      false
    )
    s.skip_validate = true
    s.save!
  end

  def current_sop_config
    ensure_sop_setting_record!
    raw = Setting.get('brisk_sop_categories')
    raw = raw.stringify_keys if raw.is_a?(Hash)
    return DEFAULT_SOP_CONFIG.deep_dup unless raw.is_a?(Hash)

    target = raw['target_minutes'].to_i
    target = DEFAULT_SOP_CONFIG['target_minutes'] if target <= 0

    cats = raw['categories']
    if !cats.is_a?(Array) || cats.empty?
      cats = DEFAULT_SOP_CONFIG['categories'].deep_dup
    else
      cats = cats.first(5).map do |c|
        h = c.is_a?(Hash) ? c.stringify_keys : {}
        color = ALLOWED_SOP_COLORS.include?(h['color']) ? h['color'] : 'primary'
        max_m = h['max_minutes'].nil? || h['max_minutes'].to_s == '' ? nil : h['max_minutes'].to_i
        { 'label' => h['label'].to_s, 'max_minutes' => max_m, 'color' => color }
      end
    end

    { 'target_minutes' => target, 'categories' => cats }
  rescue
    DEFAULT_SOP_CONFIG.deep_dup
  end

  def save_sop_config!(hash)
    setting = Setting.find_by!(name: 'brisk_sop_categories')
    setting.skip_validate = true
    setting.state_current = { value: hash }
    setting.save!
    Setting.reload
  end

  def format_target_label(minutes)
    mins = minutes.to_i
    return "≤ #{mins / 1440} Hari" if mins >= 1440 && (mins % 1440).zero?
    return "≤ #{mins / 60} Jam" if mins >= 60 && (mins % 60).zero?

    "≤ #{format_duration(mins)}"
  end

  def sop_response_payload(cfg)
    target = cfg['target_minutes'].to_i
    {
      target_minutes: target,
      target_label: format_target_label(target),
      categories: cfg['categories']
    }
  end

  def authorize_admin!
    return if current_user&.roles&.exists?(name: 'Admin')

    render json: { error: 'Hanya Administrator yang dapat mengubah pengaturan SOP pelayanan.' }, status: :forbidden
  end

  def app_timezone
    @app_timezone ||= begin
      tz = nil
      tz = current_user.preferences[:timezone] if defined?(current_user) && current_user && current_user.respond_to?(:preferences) && current_user.preferences.is_a?(Hash)
      tz.presence || Setting.get('timezone_default').presence || 'Asia/Jakarta'
    rescue
      'Asia/Jakarta'
    end
  end

  def format_time(time)
    return '-' if time.blank?
    time.in_time_zone(app_timezone).strftime('%d %b %Y, %H:%M')
  end

  def filtered_closed_tickets
    scope = Ticket.joins(:state).where(ticket_states: { name: 'closed' })

    unless current_user.roles.exists?(name: 'Admin')
      if current_user.respond_to?(:group_ids_access)
        scope = scope.where(group_id: current_user.group_ids_access('read'))
      else
        scope = scope.none
      end
    end

    if params[:from].present?
      from_date = Date.parse(params[:from]).in_time_zone(app_timezone).beginning_of_day.utc rescue nil
      scope = scope.where('tickets.created_at >= ? OR tickets.close_at >= ?', from_date, from_date) if from_date
    end

    if params[:to].present?
      to_date = Date.parse(params[:to]).in_time_zone(app_timezone).end_of_day.utc rescue nil
      scope = scope.where('tickets.created_at <= ? OR tickets.close_at <= ?', to_date, to_date) if to_date
    end

    if params[:group_id].present?
      scope = scope.where(group_id: params[:group_id].to_i)
    end

    if params[:priority_id].present?
      scope = scope.where(priority_id: params[:priority_id].to_i)
    end

    scope
  end

  def format_duration(minutes)
    return '0 mnt' if minutes.blank? || minutes.to_f <= 0

    mins = minutes.to_f.round
    return '< 1 mnt' if mins.zero?

    days = mins / 1440
    hours = (mins % 1440) / 60
    rem_mins = mins % 60

    if days > 0
      parts = ["#{days} hr"]
      parts << "#{hours} j" if hours > 0
      parts << "#{rem_mins} m" if rem_mins > 0 && days < 10
      return parts.join(' ')
    end

    parts = []
    parts << "#{hours} jam" if hours > 0
    parts << "#{rem_mins} mnt" if rem_mins > 0 || parts.empty?
    parts.join(' ')
  end

  def authorize_staff!
    is_staff = current_user.roles.where(name: ['Admin', 'Agent']).any? ||
               (current_user.respond_to?(:permissions?) && (current_user.permissions?('ticket.agent') || current_user.permissions?('admin') || current_user.permissions?('report')))

    return if is_staff

    render json: { error: 'Akses ditolak. Fitur ini hanya untuk petugas support dan administrator.' }, status: :forbidden
  end
end
