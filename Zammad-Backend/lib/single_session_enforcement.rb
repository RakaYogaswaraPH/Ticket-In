# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

module SingleSessionEnforcement
  # Open tabs poll every 10s (up to 60s when background-throttled by the browser).
  # Any session untouched longer than this window belongs to a closed browser/tab.
  ACTIVE_HEARTBEAT_WINDOW = 5.minutes
  ANONYMOUS_SESSION_TTL   = 10.minutes

  SINGLE_SESSION_MESSAGE = 'Akun sedang masuk di sesi lain. Silakan logout terlebih dahulu.'.freeze

  def show
    set_no_store_headers!

    if session[:user_id].present?
      if session[:persistent] != true || !primary_active_session_for?(session[:user_id])
        reset_session
        @_current_user = nil
      end
    end

    super
  end

  def create
    set_no_store_headers!

    # 1. Validate credentials read-only via Auth BEFORE mutating request.session.
    #    Calling authenticate_with_password directly would invoke current_user_set
    #    and poison the rejected browser's session cookie with session[:user_id].
    auth = Auth.new(
      params[:username],
      params[:password],
      two_factor_method:  params[:two_factor_method],
      two_factor_payload: params[:two_factor_payload]
    )
    auth.valid!
    user = auth.user

    raise Exceptions::Forbidden, __('Maintenance mode enabled!') if in_maintenance_mode?(user)
    raise Exceptions::NotAuthorized, Auth::Error::AuthenticationFailed::MESSAGE if !user.active

    caller_owns_active_session = session[:user_id].present? &&
                                 session[:user_id].to_i == user.id.to_i &&
                                 session[:persistent] == true

    blocked = false
    user.with_lock do
      cleanup_stale_or_invalid_sessions(user.id)
      blocked = active_session_exists?(user.id)
    end

    if blocked
      unless caller_owns_active_session
        reset_session
        @_current_user = nil
        request.session_options[:skip] = true
      end

      render json: {
        error:       SINGLE_SESSION_MESSAGE,
        error_human: SINGLE_SESSION_MESSAGE
      }, status: :forbidden
      return
    end

    # 2. Safe to establish the single authenticated session for this user.
    session.delete(:switched_from_user_id)
    authentication_check_prerequesits(user, 'session')
    initiate_session_for(user)

    output = SessionHelper
      .json_hash(user)
      .merge(
        config:     config_frontend,
        after_auth: Auth::AfterAuth.run(user, session, options: { initial: true }),
      )

    render status: :created, json: output
  rescue Auth::Error::TwoFactorRequired => e
    render json: {
      two_factor_required: {
        default_two_factor_authentication_method:    e.default_two_factor_authentication_method,
        available_two_factor_authentication_methods: e.available_two_factor_authentication_methods,
        recovery_codes_available:                    e.recovery_codes_available
      }
    }, status: :unprocessable_content
  rescue Auth::Error::Base => e
    raise Exceptions::NotAuthorized, e.message
  end

  def destroy
    uid = session[:user_id] || session['user_id'] || current_user&.id
    if uid.blank? && respond_to?(:authentication_check_only, true)
      uid = authentication_check_only&.id rescue nil
    end

    super

    set_no_store_headers!

    return if uid.blank?

    # Destroy ALL database sessions for this user + purge expired anonymous sessions
    anon_cutoff = ANONYMOUS_SESSION_TTL.ago
    ActiveRecord::SessionStore::Session.find_each do |s|
      data = s.data
      if data.is_a?(Hash) && data['user_id'].present?
        s.destroy if data['user_id'].to_i == uid.to_i
      elsif s.updated_at.present? && s.updated_at <= anon_cutoff
        s.destroy
      end
    end
  end

  private

  def set_no_store_headers!
    response.headers['Cache-Control'] = 'no-store, no-cache, must-revalidate, max-age=0'
    response.headers['Pragma']        = 'no-cache'
    response.headers['Expires']       = '0'
  end

  # Remove abandoned sessions (no heartbeat within ACTIVE_HEARTBEAT_WINDOW),
  # malformed non-persistent user sessions, and old anonymous ping-only rows.
  def cleanup_stale_or_invalid_sessions(user_id)
    cutoff      = ACTIVE_HEARTBEAT_WINDOW.ago
    anon_cutoff = ANONYMOUS_SESSION_TTL.ago

    ActiveRecord::SessionStore::Session.find_each do |s|
      data = s.data
      if data.is_a?(Hash) && data['user_id'].present?
        next unless data['user_id'].to_i == user_id.to_i

        is_non_persistent = data['persistent'] != true
        is_stale          = s.updated_at.present? && s.updated_at <= cutoff
        s.destroy if is_non_persistent || is_stale
      elsif s.updated_at.present? && s.updated_at <= anon_cutoff
        s.destroy
      end
    end
  end

  # Strict single-session check: ANY active persistent session for this user
  # blocks a new login attempt regardless of browser, incognito mode, or device.
  def active_session_exists?(user_id)
    ActiveRecord::SessionStore::Session
      .where('updated_at > ?', ACTIVE_HEARTBEAT_WINDOW.ago)
      .any? do |s|
        data = s.data
        data.is_a?(Hash) && data['user_id'].to_i == user_id.to_i && data['persistent'] == true
      end
  end

  # Defense-in-depth for /api/v1/signshow: if multiple sessions ever existed for
  # the same user, only the earliest primary session remains valid; duplicates are purged.
  def primary_active_session_for?(user_id)
    current_private_id = request.session.id&.private_id
    return false if current_private_id.blank?

    matching = ActiveRecord::SessionStore::Session
      .where('updated_at > ?', ACTIVE_HEARTBEAT_WINDOW.ago)
      .order(id: :asc)
      .select do |s|
        data = s.data
        data.is_a?(Hash) && data['user_id'].to_i == user_id.to_i && data['persistent'] == true
      end

    return false if matching.empty?

    primary = matching.first
    matching.drop(1).each(&:destroy)

    primary.session_id == current_private_id
  end

  module RequestGuard
    private

    def authentication_check_only
      if session.id && session[:user_id].present? && session[:persistent] != true
        reset_session
        @_current_user = nil
        return false
      end

      super
    end
  end
end
