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

  SAFE_IMAGE_DATA_URL = /\Adata:image\/(?:png|jpeg|jpg|webp|gif|svg\+xml|x-icon|vnd\.microsoft\.icon);base64,[A-Za-z0-9+\/=\s]+\z/
  MAX_IMAGE_DATA_LENGTH = 750_000

  # PUT /api/v1/profile
  def update
    permitted = params.permit(:firstname, :lastname, :email, :phone, :mobile, :department, :password)

    user = User.find(current_user.id)
    %i[firstname lastname email phone mobile department].each do |field|
      user[field] = permitted[field] if permitted.key?(field)
    end
    user.password = permitted[:password] if permitted[:password].present?

    if user.save
      render json: user.attributes_with_association_names, status: :ok
    else
      render json: { error: user.errors.full_messages.join(', ') }, status: :unprocessable_entity
    end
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

    payload = {
      id: target.id,
      fullname: fullname,
      email: target.email,
      role_name: role_name,
      is_staff: is_staff,
      department: target.department,
      phone: target.phone,
      mobile: target.mobile,
      image: target.image
    }

    if is_staff
      payload[:average_rating] = target.respond_to?(:average_rating) ? target.average_rating.to_f.round(2) : 0.0
      payload[:total_ratings] = target.respond_to?(:total_ratings) ? target.total_ratings.to_i : 0
    elsif current_user.roles.exists?(name: 'Admin')
      tickets = Ticket.where(customer_id: target.id).order(created_at: :desc)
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

  # GET /api/v1/ticket_users/:ticket_id
  def ticket_users
    ticket = Ticket.lookup(id: params[:ticket_id])
    return render json: { error: 'Ticket not found' }, status: :not_found if ticket.blank?

    authorize!(ticket, :show?)

    user_ids = ([ticket.customer_id, ticket.owner_id] + ticket.articles.pluck(:created_by_id)).compact.uniq
    users = User.where(id: user_ids)

    response.headers['Cache-Control'] = 'no-store'
    result = {}
    users.each do |u|
      result[u.id.to_s] = {
        id:        u.id,
        firstname: u.firstname,
        lastname:  u.lastname,
        fullname:  u.fullname.presence || [u.firstname, u.lastname].compact.join(' ').strip.presence || u.login,
        email:     u.email,
        image:     u.image,
        role_ids:  u.role_ids
      }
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
    render json: { error: e.message }, status: :unprocessable_entity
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
          return render json: { error: 'Format file gambar tidak didukung. Gunakan PNG, SVG, WebP, JPG, atau ICO.' }, status: :unprocessable_entity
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
      Setting.set('locale_default', params[:locale_default].to_s.strip)
    end
    if params[:timezone_default].present? && Setting.exists?(name: 'timezone_default')
      Setting.set('timezone_default', params[:timezone_default].to_s.strip)
    end

    render json: branding_response_payload, status: :ok
  rescue => e
    render json: { error: e.message }, status: :unprocessable_entity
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
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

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
