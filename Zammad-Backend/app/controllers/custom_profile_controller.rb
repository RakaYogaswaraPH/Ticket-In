# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class CustomProfileController < ApplicationController
  prepend_before_action :authentication_check, except: %i[show_branding]
  skip_before_action :verify_csrf_token, only: %i[show_branding]

  DEFAULT_BRISK_BRANDING = {
    'app_name'         => 'Brisk',
    'app_subtitle'     => 'IT Helpdesk',
    'header_title'     => 'Brisk — Portal Layanan IT Helpdesk',
    'organization'     => '',
    'logo_mode'        => 'icon',
    'logo_icon'        => 'zap',
    'logo_shape'       => 'rounded',
    'logo_data_url'    => '',
    'favicon_data_url' => '',
    'accent_color'     => '#FF3E00',
    'surface_theme'    => 'warm',
    'sidebar_style'    => 'match',
    'radius_preset'    => 'balanced',
    'font_preset'      => 'system',
    'login_theme'      => 'dark',
    'login_pattern'    => 'honeycomb',
    'login_heading'    => 'Masuk',
    'login_subheading' => 'Masukkan akun Anda untuk mengakses portal.',
    'footer_text'        => '',
    'show_preloader'     => true,
    'preloader_style'    => 'honeycomb',
    'preloader_theme'    => 'dark',
    'preloader_duration' => 'normal',
    'preloader_text'     => 'Memuat portal...',
    'show_powered_by'    => true
  }.freeze

  ALLOWED_BRANDING_ENUMS = {
    'logo_mode'          => %w[icon image],
    'logo_icon'          => %w[zap headset shield lifebuoy terminal building layers globe sparkles message],
    'logo_shape'         => %w[rounded circle hexagon plain],
    'surface_theme'      => %w[warm clean tinted slate],
    'sidebar_style'      => %w[match white dark],
    'radius_preset'      => %w[sharp balanced rounded],
    'font_preset'        => %w[system geometric humanist mono_accent],
    'login_theme'        => %w[dark light],
    'login_pattern'      => %w[honeycomb grid dots aurora],
    'preloader_style'    => %w[honeycomb orbital pulse_grid wave_bars minimal],
    'preloader_theme'    => %w[dark light brand],
    'preloader_duration' => %w[fast normal dramatic]
  }.freeze

  SAFE_IMAGE_DATA_URL = /\Adata:image\/(?:png|jpeg|jpg|webp|gif|x-icon|vnd\.microsoft\.icon);base64,[A-Za-z0-9+\/=\s]+\z/
  SAFE_BANNER_DATA_URL = /\Adata:image\/(?:png|jpeg|jpg|webp);base64,[A-Za-z0-9+\/=\s]+\z/
  MAX_IMAGE_DATA_LENGTH = 750_000
  MAX_BANNER_DATA_LENGTH = 1_500_000
  ALLOWED_BANNER_PRESETS = %w[default ocean sunset emerald violet rose midnight amber].freeze

  # PUT /api/v1/profile
  def update
    permitted = params.permit(:firstname, :lastname, :email, :phone, :mobile, :department, :password)

    fn = permitted[:firstname].to_s.strip if permitted.key?(:firstname)
    ln = permitted[:lastname].to_s.strip if permitted.key?(:lastname)
    dept = permitted[:department].to_s.strip if permitted.key?(:department)
    ph = permitted[:phone].to_s.strip if permitted.key?(:phone)
    mob = permitted[:mobile].to_s.strip if permitted.key?(:mobile)

    return render json: { error: 'Nama depan maksimal 10 karakter.' }, status: :unprocessable_entity if fn && fn.length > 10
    return render json: { error: 'Nama belakang maksimal 20 karakter.' }, status: :unprocessable_entity if ln && ln.length > 20
    em = permitted[:email].to_s.strip if permitted.key?(:email)
    return render json: { error: 'Email maksimal 30 karakter.' }, status: :unprocessable_entity if em && em.length > 30
    return render json: { error: 'Departemen maksimal 30 karakter.' }, status: :unprocessable_entity if dept && dept.length > 30
    if ph && (ph.length > 16 || (ph.present? && !ph.match?(/\A[0-9+\-\s]+\z/)))
      return render json: { error: 'Nomor telepon maksimal 16 karakter dan hanya boleh angka, spasi, +, atau -.' }, status: :unprocessable_entity
    end
    if mob && (mob.length > 16 || (mob.present? && !mob.match?(/\A[0-9+\-\s]+\z/)))
      return render json: { error: 'Nomor HP maksimal 16 karakter.' }, status: :unprocessable_entity
    end

    user = User.find(current_user.id)
    user.firstname  = fn   if permitted.key?(:firstname)
    user.lastname   = ln   if permitted.key?(:lastname)
    user.email      = permitted[:email].to_s.strip if permitted.key?(:email)
    user.department = dept if permitted.key?(:department)
    user.phone      = ph   if permitted.key?(:phone)
    user.mobile     = mob  if permitted.key?(:mobile)

    if permitted[:password].present?
      if params[:current_password].present?
        auth = Auth.new(user.login.presence || user.email, params[:current_password].to_s)
        begin
          auth.valid!
        rescue Auth::Error::Base
          return render json: { error: 'Kata sandi saat ini tidak sesuai.' }, status: :unprocessable_entity
        end
      end

      pw = permitted[:password].to_s
      unless strong_password?(pw)
        return render json: {
          error: 'Kata sandi harus minimal 8 karakter dan mengandung huruf besar, huruf kecil, angka, serta simbol.'
        }, status: :unprocessable_entity
      end

      user.password = pw
    end

    if params.key?(:banner)
      raw_banner = params[:banner].is_a?(ActionController::Parameters) ? params[:banner].to_unsafe_h : (params[:banner] || {})
      mode = raw_banner['mode'].to_s == 'image' ? 'image' : 'preset'
      preset = raw_banner['preset'].to_s.strip
      preset = 'default' unless ALLOWED_BANNER_PRESETS.include?(preset)
      image = raw_banner['image'].to_s.strip

      if mode == 'image'
        if image.blank?
          # Keep existing uploaded banner if no new image was sent
          existing = serialize_user_banner(user)
          if existing[:store_id].present?
            prefs = user.preferences.is_a?(Hash) ? user.preferences.deep_dup : {}
            prefs['brisk_banner'] = { 'mode' => 'image', 'preset' => preset, 'store_id' => existing[:store_id] }
            user.preferences = prefs
          else
            prefs = user.preferences.is_a?(Hash) ? user.preferences.deep_dup : {}
            prefs['brisk_banner'] = { 'mode' => 'preset', 'preset' => preset, 'store_id' => nil }
            user.preferences = prefs
          end
        elsif image.length > MAX_BANNER_DATA_LENGTH
          return render json: { error: 'Ukuran gambar banner melebihi batas maksimal 1 MB.' }, status: :unprocessable_entity
        elsif !image.match?(SAFE_BANNER_DATA_URL)
          return render json: { error: 'Format gambar banner tidak didukung. Gunakan PNG, JPG, atau WebP.' }, status: :unprocessable_entity
        else
          store_id = save_user_banner_store!(user, image)
          prefs = user.preferences.is_a?(Hash) ? user.preferences.deep_dup : {}
          prefs['brisk_banner'] = { 'mode' => 'image', 'preset' => preset, 'store_id' => store_id }
          user.preferences = prefs
        end
      else
        delete_user_banner_store!(user)
        prefs = user.preferences.is_a?(Hash) ? user.preferences.deep_dup : {}
        prefs['brisk_banner'] = { 'mode' => 'preset', 'preset' => preset, 'store_id' => nil }
        user.preferences = prefs
      end
    end

    if user.save
      payload = user.attributes_with_association_names
      payload['banner'] = serialize_user_banner(user)
      render json: payload, status: :ok
    else
      render json: { error: user.errors.full_messages.join(', ') }, status: :unprocessable_entity
    end
  end

  # GET /api/v1/user_banner/:id
  def show_banner
    target = User.lookup(id: params[:id])
    return head :not_found if target.blank?

    meta = raw_user_banner_meta(target)
    store_id = meta['store_id'].to_i
    return head :not_found if store_id <= 0

    store = find_user_banner_stores(target.id).find_by(id: store_id)
    return head :not_found if store.blank?

    content_type = store.preferences.is_a?(Hash) ? (store.preferences['Mime-Type'] || store.preferences[:'Mime-Type']) : nil
    content_type = 'image/webp' if content_type.blank?

    response.headers['Cache-Control'] = 'private, max-age=3600'
    response.headers['Content-Security-Policy'] = "default-src 'none'; sandbox"
    response.headers['X-Content-Type-Options'] = 'nosniff'
    send_data store.content, type: content_type, disposition: 'inline'
  end

  # GET /api/v1/user_hover_card/:id
  def hover_card
    target = User.lookup(id: params[:id])
    return render json: { error: 'User not found' }, status: :not_found if target.blank?

    target_roles = target.roles.pluck(:name)
    is_staff = (target_roles & %w[Admin Agent]).any?
    role_name = if target_roles.include?('Admin')
                  'Superadmin'
                elsif target_roles.include?('Agent')
                  'Agent'
                else
                  target_roles.first || 'Customer'
                end

    fullname = target.fullname.presence || [target.firstname, target.lastname].compact.join(' ').strip.presence || target.login

    viewer_roles = current_user.roles.pluck(:name)
    viewer_is_admin = viewer_roles.include?('Admin')

    payload = {
      id: target.id,
      fullname: fullname,
      role_name: role_name,
      department: target.department.presence,
      is_staff: is_staff,
      image: target.image,
      banner: serialize_user_banner(target)
    }

    if viewer_is_admin
      payload[:email] = target.email
      payload[:phone] = target.phone
      payload[:mobile] = target.mobile
    end

    if is_staff && (can_view_agent_reviews?(current_user) || target.id == current_user.id)
      payload[:can_view_reviews] = true
      payload[:average_rating] = target.respond_to?(:average_rating) ? target.average_rating.to_f.round(2) : 0.0
      payload[:total_ratings] = target.respond_to?(:total_ratings) ? target.total_ratings.to_i : 0
    elsif is_staff
      payload[:can_view_reviews] = false
    elsif (viewer_roles & %w[Admin Agent]).any?
      tickets = accessible_tickets_for_viewer.where(customer_id: target.id).order(created_at: :desc)
      payload[:can_view_tickets] = true
      payload[:ticket_count] = tickets.count
      payload[:recent_tickets] = tickets.limit(5).map do |t|
        {
          id: t.id,
          number: t.number,
          title: t.title,
          state: t.state&.name,
          created_at: t.created_at
        }
      end
    else
      payload[:can_view_tickets] = false
    end

    render json: payload, status: :ok
  end

  # POST /api/v1/presence/ping
  def presence_ping
    touch_user_presence!(current_user.id)
    render json: {
      ok: true,
      server_time: Time.current.iso8601,
      can_view_users_overview: can_view_users_overview?(current_user)
    }, status: :ok
  end

  # GET /api/v1/users_overview
  def users_overview
    unless can_view_users_overview?(current_user)
      raise Exceptions::Forbidden, 'Anda tidak memiliki izin untuk mengakses halaman Pengguna. Minta Admin mengaktifkan hak akses "users_overview" pada Role Anda.'
    end

    viewer_is_admin = current_user.roles.exists?(name: 'Admin')
    touch_user_presence!(current_user.id)

    closed_names = %w[closed selesai merged removed]
    closed_state_ids = Ticket::State.where('LOWER(name) IN (?)', closed_names).pluck(:id)
    base_scope = accessible_tickets_for_viewer
    active_tickets_scope = if closed_state_ids.any?
                             base_scope.where.not(state_id: closed_state_ids)
                           else
                             base_scope
                           end
    active_tickets = active_tickets_scope.includes(:state, :priority, :owner, :customer).order(updated_at: :desc).to_a

    # Map every staff member who OWNS or has REPLIED (article) to each active ticket
    active_ticket_ids = active_tickets.map(&:id)
    repliers_by_ticket = Hash.new { |h, k| h[k] = [] }
    if active_ticket_ids.any?
      Ticket::Article.where(ticket_id: active_ticket_ids)
                     .where.not(created_by_id: [nil, 1])
                     .pluck(:ticket_id, :created_by_id)
                     .each do |tid, uid|
        repliers_by_ticket[tid] << uid
      end
    end

    users = User.where(active: true).where.not(id: 1).includes(:roles).order(:firstname, :lastname, :login).to_a
    staff_ids = users.select { |u| (u.roles.map(&:name) & %w[Admin Agent]).any? }.map(&:id).to_set

    tickets_by_staff = Hash.new { |h, k| h[k] = [] }
    tickets_by_customer = Hash.new { |h, k| h[k] = [] }
    active_tickets.each do |t|
      involved_staff = []
      involved_staff << t.owner_id if t.owner_id.present? && staff_ids.include?(t.owner_id)
      repliers_by_ticket[t.id].each do |uid|
        involved_staff << uid if staff_ids.include?(uid)
      end
      involved_staff.uniq.each do |uid|
        tickets_by_staff[uid] << t
      end

      tickets_by_customer[t.customer_id] << t if t.customer_id.present? && t.customer_id != 1
    end

    online_count = 0
    staff_list = []
    customer_list = []

    users.each do |u|
      roles = u.roles.map(&:name)
      is_admin = roles.include?('Admin')
      is_agent = roles.include?('Agent')
      is_staff = is_admin || is_agent
      role_name = if is_admin
                    'Superadmin'
                  elsif is_agent
                    'Agent'
                  else
                    'Customer'
                  end
      fullname = u.fullname.presence || [u.firstname, u.lastname].compact.join(' ').strip.presence || u.login

      presence = user_presence_info(u)
      online_count += 1 if presence[:online]

      base = {
        id: u.id,
        fullname: fullname,
        role_name: role_name,
        is_staff: is_staff,
        active: u.active,
        image: u.image,
        department: viewer_is_admin ? u.department : nil,
        online: presence[:online],
        last_seen: presence[:last_seen],
        last_login: u.last_login,
        banner: serialize_user_banner(u)
      }
      base[:email] = u.email if viewer_is_admin

      if is_staff
        assigned = tickets_by_staff[u.id]
        staff_list << base.merge(
          average_rating: u.respond_to?(:average_rating) ? u.average_rating.to_f.round(2) : 0.0,
          total_ratings: u.respond_to?(:total_ratings) ? u.total_ratings.to_i : 0,
          active_ticket_count: assigned.size,
          active_tickets: assigned.first(20).map do |t|
            {
              id: t.id,
              number: t.number,
              title: t.title,
              state: t.state&.name,
              priority: t.priority&.name,
              customer_name: t.customer ? (t.customer.fullname.presence || t.customer.login) : nil,
              updated_at: t.updated_at
            }
          end
        )
      else
        submitted = tickets_by_customer[u.id]
        customer_list << base.merge(
          active_ticket_count: submitted.size,
          active_tickets: submitted.first(20).map do |t|
            {
              id: t.id,
              number: t.number,
              title: t.title,
              state: t.state&.name,
              priority: t.priority&.name,
              owner_name: (t.owner && t.owner_id != 1) ? (t.owner.fullname.presence || t.owner.login) : nil,
              updated_at: t.updated_at
            }
          end
        )
      end
    end

    # Sort online users first, then active tickets desc, then name
    sorter = ->(u) { [u[:online] ? 0 : 1, -u[:active_ticket_count], u[:fullname].to_s.downcase] }
    staff_list.sort_by!(&sorter)
    customer_list.sort_by!(&sorter)

    render json: {
      server_time: Time.current.iso8601,
      summary: {
        total_active_users: staff_list.size + customer_list.size,
        online_users: online_count,
        total_staff: staff_list.size,
        busy_staff: staff_list.count { |u| u[:active_ticket_count] > 0 },
        total_customers: customer_list.size,
        customers_with_active_tickets: customer_list.count { |u| u[:active_ticket_count] > 0 },
        total_active_tickets: active_tickets.size
      },
      staff: staff_list,
      customers: customer_list
    }, status: :ok
  end

  # GET /api/v1/user_profile/:id
  def profile_detail
    target = User.lookup(id: params[:id])
    return render json: { error: 'Pengguna tidak ditemukan.' }, status: :not_found if target.blank?

    viewer_roles = current_user.roles.pluck(:name)
    viewer_is_admin = viewer_roles.include?('Admin')
    viewer_is_agent = viewer_roles.include?('Agent')
    is_self = current_user.id == target.id

    target_roles = target.roles.pluck(:name)
    target_is_admin = target_roles.include?('Admin')
    target_is_agent = target_roles.include?('Agent')
    target_is_staff = target_is_admin || target_is_agent

    role_name = if target_is_admin
                  'Superadmin'
                elsif target_is_agent
                  'Agent'
                else
                  target_roles.first || 'Customer'
                end

    fullname = target.fullname.presence || [target.firstname, target.lastname].compact.join(' ').strip.presence || target.login

    payload = {
      id: target.id,
      fullname: fullname,
      firstname: target.firstname,
      lastname: target.lastname,
      role_name: role_name,
      department: target.department.presence,
      is_staff: target_is_staff,
      is_self: is_self,
      viewer_is_admin: viewer_is_admin,
      viewer_is_agent: viewer_is_agent,
      image: target.image,
      banner: serialize_user_banner(target)
    }

    if viewer_is_admin || is_self
      payload[:email] = target.email
      payload[:phone] = target.phone
      payload[:mobile] = target.mobile
    end

    if viewer_is_admin
      payload[:organization] = target.organization&.name
      payload[:created_at] = target.created_at
      payload[:login] = target.login
      payload[:active] = target.active
      payload[:address] = target.address
      payload[:note] = target.note
      payload[:last_login] = target.last_login
      payload[:roles] = target_roles
      payload[:groups] = target.groups.pluck(:name).sort
    end

    if target_is_staff
      unless can_view_agent_reviews?(current_user) || is_self
        payload[:can_view_reviews] = false
        return render json: payload, status: :ok
      end

      payload[:can_view_reviews] = true
      can_see_ticket_details = viewer_is_admin || is_self
      reviews = []

      if defined?(TicketRating)
        records = TicketRating.where(agent_id: target.id).order(created_at: :desc).limit(50)
        tickets_by_id = can_see_ticket_details ? Ticket.where(id: records.map(&:ticket_id).uniq).index_by(&:id) : {}
        customers_by_id = can_see_ticket_details ? User.where(id: records.map(&:customer_id).uniq).index_by(&:id) : {}

        reviews = records.map do |r|
          entry = {
            id: r.id,
            rating: r.rating,
            comment: r.comment,
            created_at: r.created_at
          }
          if can_see_ticket_details
            ticket = tickets_by_id[r.ticket_id]
            customer = customers_by_id[r.customer_id]
            entry[:ticket_id] = r.ticket_id
            entry[:ticket_number] = ticket&.number
            entry[:ticket_title] = ticket&.title
            entry[:customer_id] = r.customer_id
            entry[:customer_name] = customer ? (customer.fullname.presence || [customer.firstname, customer.lastname].compact.join(' ').strip.presence || customer.login) : nil
          end
          entry
        end
      end

      payload[:ratings] = {
        average: target.respond_to?(:average_rating) ? target.average_rating.to_f.round(2) : 0.0,
        total: target.respond_to?(:total_ratings) ? target.total_ratings.to_i : 0,
        can_see_ticket_details: can_see_ticket_details,
        reviews: reviews
      }

      if viewer_is_admin
        closed_state_ids = Ticket::State.where(name: %w[closed selesai]).pluck(:id)
        handled_scope = Ticket.where(owner_id: target.id)
        payload[:staff_stats] = {
          handled_tickets_count: handled_scope.count,
          closed_tickets_count: closed_state_ids.any? ? handled_scope.where(state_id: closed_state_ids).count : 0
        }
      end
    elsif viewer_is_admin || viewer_is_agent || is_self
      base_scope = is_self ? Ticket.where(customer_id: target.id) : accessible_tickets_for_viewer.where(customer_id: target.id)
      tickets = base_scope.order(created_at: :desc)
      payload[:can_view_tickets] = true
      payload[:ticket_count] = tickets.count
      payload[:tickets] = tickets.limit(50).map do |t|
        {
          id: t.id,
          number: t.number,
          title: t.title,
          state: t.state&.name,
          priority: t.priority&.name,
          group: t.group&.name,
          created_at: t.created_at,
          updated_at: t.updated_at
        }
      end
    else
      payload[:can_view_tickets] = false
      payload[:tickets] = []
    end

    render json: payload, status: :ok
  end

  # GET /api/v1/ticket_users/:ticket_id
  def ticket_users
    ticket = Ticket.lookup(id: params[:ticket_id])
    return render json: { error: 'Ticket not found' }, status: :not_found if ticket.blank?

    authorize!(ticket, :show?)

    user_ids = ([ticket.customer_id, ticket.owner_id] + ticket.articles.pluck(:created_by_id)).compact.uniq
    users = User.where(id: user_ids)

    viewer_is_admin = current_user.roles.exists?(name: 'Admin')
    response.headers['Cache-Control'] = 'no-store'
    result = {}
    users.each do |u|
      entry = {
        id:        u.id,
        firstname: u.firstname,
        lastname:  u.lastname,
        fullname:  u.fullname.presence || [u.firstname, u.lastname].compact.join(' ').strip.presence || u.login,
        image:     u.image,
        role_ids:  u.role_ids
      }
      entry[:email] = u.email if viewer_is_admin
      result[u.id.to_s] = entry
    end

    render json: result, status: :ok
  end

  # DELETE /api/v1/admin/users/:id
  def destroy_user
    raise Exceptions::Forbidden, 'Akses ditolak.' unless current_user.permissions?('admin.user')

    target = User.find_by(id: params[:id])
    return render json: { error: 'User tidak ditemukan.' }, status: :not_found if target.blank?

    if target.id == 1
      return render json: { error: 'User sistem bawaan tidak dapat dihapus.' }, status: :unprocessable_entity
    end

    if target.id == current_user.id
      return render json: { error: 'Anda tidak dapat menghapus akun yang sedang digunakan.' }, status: :unprocessable_entity
    end

    ActiveRecord::Base.transaction do
      if defined?(TicketRating)
        TicketRating.where(agent_id: target.id).or(TicketRating.where(customer_id: target.id)).delete_all
      end
      target.update!(active: false)
      target.destroy_dependent_associations
      target.destroy!
    end

    render json: { ok: true }, status: :ok
  rescue => e
    Rails.logger.error("[CustomProfileController#destroy_user] #{e.class}: #{e.message}")
    render json: { error: 'Gagal menghapus akun pengguna.' }, status: :unprocessable_entity
  end

  # GET /api/v1/branding
  def show_branding
    response.headers['Cache-Control'] = 'no-store'
    render json: branding_response_payload, status: :ok
  end

  # PUT /api/v1/branding
  def update_branding
    ensure_branding_admin!
    ensure_branding_setting_record!

    incoming = params[:branding].is_a?(ActionController::Parameters) ? params[:branding].to_unsafe_h : (params[:branding] || {})
    current  = current_branding_hash
    merged   = DEFAULT_BRISK_BRANDING.merge(current)

    %w[app_name app_subtitle header_title organization login_heading login_subheading footer_text preloader_text].each do |key|
      next unless incoming.key?(key) || incoming.key?(key.to_sym)

      val = (incoming[key] || incoming[key.to_sym]).to_s.strip[0, 140]
      merged[key] = val
    end

    merged['app_name'] = 'Brisk' if merged['app_name'].blank?

    ALLOWED_BRANDING_ENUMS.each do |key, allowed|
      next unless incoming.key?(key) || incoming.key?(key.to_sym)

      val = (incoming[key] || incoming[key.to_sym]).to_s.strip
      merged[key] = val if allowed.include?(val)
    end

    if incoming.key?('accent_color') || incoming.key?(:accent_color)
      hex = (incoming['accent_color'] || incoming[:accent_color]).to_s.strip.upcase
      unless hex.match?(/\A#[0-9A-F]{6}\z/)
        return render json: { error: 'Format warna aksen harus berupa kode HEX 6 digit (contoh: #FF3E00).' }, status: :unprocessable_entity
      end

      merged['accent_color'] = hex
    end

    %w[show_preloader show_powered_by].each do |key|
      next unless incoming.key?(key) || incoming.key?(key.to_sym)

      raw = incoming.key?(key) ? incoming[key] : incoming[key.to_sym]
      merged[key] = ActiveModel::Type::Boolean.new.cast(raw)
    end

    %w[logo_data_url favicon_data_url].each do |key|
      next unless incoming.key?(key) || incoming.key?(key.to_sym)

      raw = (incoming[key] || incoming[key.to_sym]).to_s.strip
      if raw.blank?
        merged[key] = ''
      else
        if raw.length > MAX_IMAGE_DATA_LENGTH
          return render json: { error: 'Ukuran file gambar terlalu besar (maksimal ~500 KB).' }, status: :unprocessable_entity
        end
        unless raw.match?(SAFE_IMAGE_DATA_URL)
          return render json: { error: 'Format file gambar tidak didukung. Gunakan PNG, WebP, JPG, GIF, atau ICO.' }, status: :unprocessable_entity
        end

        merged[key] = raw
      end
    end

    merged['logo_mode'] = 'icon' if merged['logo_mode'] == 'image' && merged['logo_data_url'].blank?

    save_branding_hash!(merged)

    # Sync core Zammad branding settings so emails & system metadata match
    Setting.set('product_name', merged['app_name']) if Setting.exists?(name: 'product_name')
    Setting.set('organization', merged['organization']) if Setting.exists?(name: 'organization')

    if params[:locale_default].present? && Setting.exists?(name: 'locale_default')
      loc = params[:locale_default].to_s.strip
      if loc.match?(/\A[a-z]{2}(?:-[a-zA-Z]{2})?\z/)
        Setting.set('locale_default', loc)
      end
    end
    if params[:timezone_default].present? && Setting.exists?(name: 'timezone_default')
      tz = params[:timezone_default].to_s.strip
      if defined?(TZInfo::Timezone) && TZInfo::Timezone.all_identifiers.include?(tz)
        Setting.set('timezone_default', tz)
      end
    end

    render json: branding_response_payload, status: :ok
  rescue => e
    Rails.logger.error("[CustomProfileController#update_branding] #{e.class}: #{e.message}")
    render json: { error: 'Gagal menyimpan konfigurasi branding.' }, status: :unprocessable_entity
  end

  # POST /api/v1/branding/reset
  def reset_branding
    ensure_branding_admin!
    ensure_branding_setting_record!

    defaults = DEFAULT_BRISK_BRANDING.dup
    save_branding_hash!(defaults)
    Setting.set('product_name', defaults['app_name']) if Setting.exists?(name: 'product_name')

    render json: branding_response_payload, status: :ok
  rescue => e
    Rails.logger.error("[CustomProfileController#reset_branding] #{e.class}: #{e.message}")
    render json: { error: 'Gagal mereset konfigurasi branding.' }, status: :unprocessable_entity
  end

  private

  def accessible_tickets_for_viewer
    if current_user.roles.exists?(name: 'Admin') || (current_user.respond_to?(:permissions?) && current_user.permissions?('admin'))
      Ticket.all
    elsif current_user.respond_to?(:group_ids_access)
      Ticket.where(group_id: current_user.group_ids_access('read'))
    else
      Ticket.where(customer_id: current_user.id)
    end
  end

  def valid_banner_magic_bytes?(binary, mime)
    return false if binary.blank?

    case mime
    when 'image/png'
      binary.bytesize >= 8 && binary.byteslice(0, 8) == "\x89PNG\r\n\x1A\n".b
    when 'image/jpeg'
      binary.bytesize >= 3 && binary.byteslice(0, 3) == "\xFF\xD8\xFF".b
    when 'image/webp'
      binary.bytesize >= 12 &&
        binary.byteslice(0, 4) == 'RIFF'.b &&
        binary.byteslice(8, 4) == 'WEBP'.b
    else
      false
    end
  end

  def can_view_agent_reviews?(user)
    return false if user.blank?
    return true if user.roles.exists?(name: 'Admin')

    user.permissions?('agent_reviews')
  rescue
    false
  end

  def can_view_users_overview?(user)
    return false if user.blank?

    user.roles.exists?(name: 'Admin') ||
      user.permissions?('users_overview') ||
      user.permissions?('admin.user')
  rescue
    false
  end

  def touch_user_presence!(user_id)
    now = Time.current
    Rails.cache.write("brisk:presence:online:#{user_id}", now.iso8601, expires_in: 90.seconds)
    Rails.cache.write("brisk:presence:last_seen:#{user_id}", now.iso8601, expires_in: 30.days)
  end

  def user_presence_info(user)
    online_raw = Rails.cache.read("brisk:presence:online:#{user.id}")
    last_seen_raw = Rails.cache.read("brisk:presence:last_seen:#{user.id}")

    online = online_raw.present?
    candidates = []
    candidates << Time.zone.parse(last_seen_raw.to_s) if last_seen_raw.present?
    candidates << user.last_login if user.last_login.present?

    last_seen = candidates.compact.max
    { online: online, last_seen: last_seen&.iso8601 }
  rescue => e
    Rails.logger.warn("Presence lookup failed for user #{user.id}: #{e.message}")
    { online: false, last_seen: user.last_login&.iso8601 }
  end

  def strong_password?(pw)
    pw.length >= 8 &&
      pw.match?(/[A-Z]/) &&
      pw.match?(/[a-z]/) &&
      pw.match?(/\d/) &&
      pw.match?(/[^A-Za-z0-9\s]/)
  end

  def raw_user_banner_meta(user)
    raw = user.preferences.is_a?(Hash) ? (user.preferences['brisk_banner'] || user.preferences[:brisk_banner]) : nil
    raw = raw.stringify_keys if raw.is_a?(Hash)
    raw.is_a?(Hash) ? raw : {}
  end

  def save_user_banner_store!(user, data_url)
    match = data_url.match(/\Adata:(image\/(?:png|jpeg|jpg|webp));base64,(.+)\z/m)
    raise 'Format gambar banner tidak valid.' unless match

    mime = match[1] == 'image/jpg' ? 'image/jpeg' : match[1]
    ext = case mime
          when 'image/png' then 'png'
          when 'image/jpeg' then 'jpg'
          else 'webp'
          end
    binary = Base64.decode64(match[2].gsub(/\s+/, ''))
    raise 'Ukuran gambar banner melebihi batas maksimal 1 MB.' if binary.bytesize > 1_100_000
    raise 'Isi file gambar banner tidak sesuai dengan format yang diizinkan.' unless valid_banner_magic_bytes?(binary, mime)

    delete_user_banner_store!(user)

    store = Store.create!(
      object:        'UserBanner',
      o_id:          user.id,
      data:          binary,
      filename:      "banner_#{user.id}.#{ext}",
      preferences:   { 'Mime-Type' => mime },
      created_by_id: current_user.id
    )
    store.id
  end

  def find_user_banner_stores(user_id)
    obj = Store::Object.find_by(name: 'UserBanner')
    return Store.none if obj.blank?

    Store.where(store_object_id: obj.id, o_id: user_id)
  end

  def delete_user_banner_store!(user)
    find_user_banner_stores(user.id).find_each(&:destroy!)
  rescue => e
    Rails.logger.warn("Failed to remove old user banner store for user #{user.id}: #{e.message}")
  end

  def serialize_user_banner(user)
    saved = raw_user_banner_meta(user)
    store_id = saved['store_id'].to_i
    mode = saved['mode'] == 'image' && store_id > 0 ? 'image' : 'preset'
    preset = ALLOWED_BANNER_PRESETS.include?(saved['preset']) ? saved['preset'] : 'default'
    image_url = mode == 'image' ? "/api/v1/user_banner/#{user.id}?v=#{store_id}" : ''
    { mode: mode, preset: preset, image: image_url, store_id: (mode == 'image' ? store_id : nil) }
  end

  def ensure_branding_admin!
    return if current_user&.permissions?('admin.branding') || current_user&.permissions?('admin')

    raise Exceptions::Forbidden, 'Hanya Administrator yang dapat mengubah pengaturan branding.'
  end

  def ensure_branding_setting_record!
    return if Setting.exists?(name: 'brisk_branding')

    s = Setting.new(
      title:         'Portal Branding Configuration',
      name:          'brisk_branding',
      area:          'Custom::Branding',
      description:   'Visual branding, logo, theme palette, and login customization for the web portal.',
      options:       {},
      state_initial: { value: DEFAULT_BRISK_BRANDING },
      state_current: { value: DEFAULT_BRISK_BRANDING },
      preferences:   { permission: ['admin.branding'] },
      frontend:      true
    )
    s.skip_validate = true
    s.save!
  end

  def current_branding_hash
    ensure_branding_setting_record!
    raw = Setting.get('brisk_branding')
    raw = raw.stringify_keys if raw.is_a?(Hash)
    saved = raw.is_a?(Hash) ? raw : {}
    merged = DEFAULT_BRISK_BRANDING.merge(saved)
    if saved['organization'].blank? && Setting.exists?(name: 'organization')
      merged['organization'] = Setting.get('organization').to_s
    end
    merged
  end

  def save_branding_hash!(hash)
    setting = Setting.find_by!(name: 'brisk_branding')
    setting.skip_validate = true
    setting.state_current = { value: hash }
    setting.save!
    Setting.reload
  end

  def branding_response_payload
    {
      branding: current_branding_hash,
      system:   {
        product_name:     Setting.exists?(name: 'product_name') ? Setting.get('product_name') : 'Brisk',
        organization:     Setting.exists?(name: 'organization') ? Setting.get('organization') : '',
        locale_default:   Setting.exists?(name: 'locale_default') ? Setting.get('locale_default') : 'en-us',
        timezone_default: Setting.exists?(name: 'timezone_default') ? Setting.get('timezone_default') : 'UTC'
      }
    }
  end
end
