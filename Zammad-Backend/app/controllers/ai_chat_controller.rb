# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'net/http'
require 'uri'
require 'json'
require 'securerandom'
require 'resolv'
require 'ipaddr'

class AIChatController < ApplicationController
  prepend_before_action :authentication_check
  before_action :authorize_admin!, only: %i[admin_show admin_update admin_test]

  SETTING_NAME         = 'brisk_ai_assistant'.freeze
  PENDING_ACTION_TTL   = 15.minutes
  ENCRYPTED_KEY_PREFIX = 'enc:v1:'.freeze

  DEFAULT_CONFIG = {
    'enabled'         => false,
    'provider'        => 'google_ai_studio',
    'base_url'        => 'https://generativelanguage.googleapis.com/v1beta/openai',
    'model'           => 'gemini-3.5-flash-lite',
    'api_key'         => '',
    'bot_name'        => 'Asisten AI',
    'greeting'        => 'Halo! Ada yang bisa saya bantu seputar tiket atau tindakan operasional hari ini?',
    'system_prompt'   => 'Kamu adalah asisten AI sekaligus co-pilot operasional helpdesk yang ramah, ringkas, dan akurat dalam Bahasa Indonesia. Jawab pertanyaan berdasarkan kondisi aplikasi real-time yang diberikan, dan gunakan tool/fungsi yang tersedia apabila pengguna meminta mencari detail tiket atau melakukan tindakan pada tiket (seperti menutup tiket, mengubah status/prioritas/group/agent, membalas tiket, atau membuat tiket bagi customer). Selalu sebut nomor tiket dengan format #nomor (contoh: #14005). Jangan pernah mengarang data yang tidak ada pada konteks.',
    'temperature'     => 0.3,
    'allow_customers' => true,
    'enable_actions'  => true,
  }.freeze

  # GET /api/v1/ai_chat/config
  def widget_config
    cfg = load_config
    allowed = allowed_for_user?(cfg)

    render json: {
      enabled:        cfg['enabled'] == true && allowed,
      configured:     cfg['base_url'].present? && cfg['model'].present? && (cfg['api_key'].present? || local_endpoint?(cfg['base_url'])),
      bot_name:       cfg['bot_name'].presence || DEFAULT_CONFIG['bot_name'],
      greeting:       cfg['greeting'].presence || DEFAULT_CONFIG['greeting'],
      is_staff:       staff_user?,
      enable_actions: cfg['enable_actions'] != false,
    }, status: :ok
  end

  # GET /api/v1/ai_chat/admin/config
  def admin_show
    cfg = load_config
    raw_key = cfg['api_key'].to_s

    render json: {
      enabled:         cfg['enabled'] == true,
      provider:        cfg['provider'],
      base_url:        cfg['base_url'],
      model:           cfg['model'],
      bot_name:        cfg['bot_name'],
      greeting:        cfg['greeting'],
      system_prompt:   cfg['system_prompt'],
      temperature:     cfg['temperature'].to_f,
      allow_customers: cfg['allow_customers'] != false,
      enable_actions:  cfg['enable_actions'] != false,
      has_api_key:     raw_key.present?,
      api_key_masked:  mask_key(raw_key),
    }, status: :ok
  end

  # PUT /api/v1/ai_chat/admin/config
  def admin_update
    current = load_config
    input = params[:config].is_a?(ActionController::Parameters) ? params[:config].to_unsafe_h : params.to_unsafe_h

    next_cfg = current.dup
    next_cfg['enabled']         = ActiveModel::Type::Boolean.new.cast(input['enabled']) if input.key?('enabled')
    next_cfg['provider']        = input['provider'].to_s.strip.presence || 'custom' if input.key?('provider')
    next_cfg['base_url']        = normalize_base_url(input['base_url']) if input.key?('base_url')
    next_cfg['model']           = input['model'].to_s.strip if input.key?('model')
    next_cfg['bot_name']        = input['bot_name'].to_s.strip.presence || DEFAULT_CONFIG['bot_name'] if input.key?('bot_name')
    next_cfg['greeting']        = input['greeting'].to_s.strip.presence || DEFAULT_CONFIG['greeting'] if input.key?('greeting')
    next_cfg['system_prompt']   = input['system_prompt'].to_s.strip.presence || DEFAULT_CONFIG['system_prompt'] if input.key?('system_prompt')
    next_cfg['allow_customers'] = ActiveModel::Type::Boolean.new.cast(input['allow_customers']) if input.key?('allow_customers')
    next_cfg['enable_actions']  = ActiveModel::Type::Boolean.new.cast(input['enable_actions']) if input.key?('enable_actions')

    if input.key?('temperature')
      temp = input['temperature'].to_f
      next_cfg['temperature'] = [[temp, 0.0].max, 1.5].min.round(2)
    end

    if next_cfg['base_url'].present?
      validate_ai_endpoint_url!(next_cfg['base_url'])
    end

    if ActiveModel::Type::Boolean.new.cast(input['clear_api_key'])
      next_cfg['api_key'] = ''
    elsif input['api_key'].to_s.strip.present?
      next_cfg['api_key'] = input['api_key'].to_s.strip
    end

    save_config!(next_cfg)

    render json: {
      success:        true,
      message:        'Konfigurasi Asisten AI berhasil disimpan.',
      has_api_key:    next_cfg['api_key'].present?,
      api_key_masked: mask_key(next_cfg['api_key']),
    }, status: :ok
  rescue Exceptions::UnprocessableContent => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  # POST /api/v1/ai_chat/admin/test
  def admin_test
    current = load_config
    input = params[:config].is_a?(ActionController::Parameters) ? params[:config].to_unsafe_h : params.to_unsafe_h

    test_cfg = current.dup
    new_base_url = input['base_url'].present? ? normalize_base_url(input['base_url']) : nil
    base_url_changed = new_base_url.present? && new_base_url != current['base_url']

    test_cfg['base_url'] = new_base_url if new_base_url.present?
    test_cfg['model']    = input['model'].to_s.strip if input['model'].present?

    if input['api_key'].to_s.strip.present?
      test_cfg['api_key'] = input['api_key'].to_s.strip
    elsif base_url_changed
      # Never send the stored API key to an unsaved/different endpoint URL
      test_cfg['api_key'] = ''
    end

    if test_cfg['base_url'].blank? || test_cfg['model'].blank?
      return render json: { error: 'Base URL dan nama Model wajib diisi sebelum pengujian.' }, status: :unprocessable_entity
    end

    validate_ai_endpoint_url!(test_cfg['base_url'])

    if test_cfg['api_key'].blank? && !local_endpoint?(test_cfg['base_url'])
      return render json: { error: 'API Key belum diisi.' }, status: :unprocessable_entity
    end

    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    res = call_openai_compatible(
      test_cfg,
      [
        { role: 'system', content: 'Balas sangat singkat (maksimal 1 kalimat) dalam Bahasa Indonesia.' },
        { role: 'user', content: 'Tes koneksi: balas dengan "Koneksi berhasil!"' }
      ],
      max_tokens: 512
    )
    elapsed_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round

    render json: {
      success:    true,
      latency_ms: elapsed_ms,
      model:      test_cfg['model'],
      reply:      res[:content],
    }, status: :ok
  rescue Exceptions::UnprocessableContent => e
    render json: { error: e.message }, status: :unprocessable_entity
  rescue => e
    Rails.logger.error("[AIChatController#admin_test] #{e.class}: #{e.message}")
    render json: { error: e.message }, status: :bad_gateway
  end

  # POST /api/v1/ai_chat
  def chat
    cfg = load_config

    unless cfg['enabled'] == true && allowed_for_user?(cfg)
      return render json: { error: 'Fitur Asisten AI sedang dinonaktifkan.' }, status: :forbidden
    end

    if cfg['base_url'].blank? || cfg['model'].blank? || (cfg['api_key'].blank? && !local_endpoint?(cfg['base_url']))
      return render json: {
        error: 'Asisten AI belum dikonfigurasi. Silakan minta Administrator mengatur API Key & Model di Pengaturan > AI Assistant.'
      }, status: :service_unavailable
    end

    raw_messages = Array(params[:messages]).last(12)
    clean_messages = raw_messages.filter_map do |m|
      h = m.is_a?(ActionController::Parameters) ? m.to_unsafe_h : m
      next unless h.is_a?(Hash)

      role = h['role'].to_s
      next unless %w[user assistant].include?(role)

      content = h['content'].to_s.strip
      next if content.blank?

      { role: role, content: content.slice(0, 3000) }
    end

    if clean_messages.empty? || clean_messages.last[:role] != 'user'
      return render json: { error: 'Pesan tidak boleh kosong.' }, status: :unprocessable_entity
    end

    actions_enabled = cfg['enable_actions'] != false
    tools = actions_enabled ? available_tools_for_user : []

    live_context = build_live_context
    action_rules = if actions_enabled
                     if staff_user?
                       'ATURAN TINDAKAN AGENT: Jika pengguna meminta melakukan aksi pada tiket (menutup tiket, mengubah status/prioritas/group/agent, atau mengirim balasan/catatan internal), WAJIB panggil fungsi/tool yang sesuai. Jangan pernah mengklaim tiket sudah ditutup/diubah jika kamu belum memanggil tool-nya, karena setiap aksi memerlukan konfirmasi tombol dari pengguna. Jika pengguna ingin mencari tiket lama atau membaca isi percakapan tiket tertentu, panggil tool cari_tiket atau detail_tiket.'
                     else
                       'ATURAN TINDAKAN CUSTOMER: Jika pelanggan meminta membuat tiket/laporan baru atau membalas tiket miliknya sendiri, panggil tool buat_tiket atau balas_tiket_saya. Jangan pernah mengklaim tiket sudah dibuat/dibalas tanpa memanggil tool.'
                     end
                   else
                     'Mode tindakan otomatis sedang dinonaktifkan oleh Administrator; jawab pertanyaan secara informatif saja.'
                   end

    system_prompt = [
      cfg['system_prompt'].presence || DEFAULT_CONFIG['system_prompt'],
      '',
      action_rules,
      '',
      '=== KONDISI APLIKASI SAAT INI (REAL-TIME) ===',
      live_context,
      '=== AKHIR KONTEKS ==='
    ].join("\n")

    payload_messages = [{ role: 'system', content: system_prompt }] + clean_messages
    ai_res = call_openai_compatible(cfg, payload_messages, max_tokens: 2048, tools: tools)

    # Handle tool calls (read-only tools execute immediately; mutating tools return a confirmation card)
    if ai_res[:tool_calls].present?
      handled = handle_tool_calls(cfg, payload_messages, ai_res, tools)
      return render json: {
        reply:          handled[:reply],
        pending_action: handled[:pending_action],
        model:          cfg['model'],
        bot_name:       cfg['bot_name'],
      }, status: :ok
    end

    render json: {
      reply:    ai_res[:content],
      model:    cfg['model'],
      bot_name: cfg['bot_name'],
    }, status: :ok
  rescue => e
    Rails.logger.error("[AIChatController] #{e.class}: #{e.message}")
    render json: { error: e.message }, status: :bad_gateway
  end

  # POST /api/v1/ai_chat/confirm_action
  def confirm_action
    cfg = load_config
    unless cfg['enabled'] == true && allowed_for_user?(cfg) && cfg['enable_actions'] != false
      return render json: { error: 'Fitur tindakan Asisten AI tidak diizinkan.' }, status: :forbidden
    end

    action_id = params[:action_id].to_s.strip
    if action_id.blank?
      return render json: { error: 'ID aksi tidak valid.' }, status: :unprocessable_entity
    end

    cache_key = pending_action_cache_key(action_id)
    stored = Rails.cache.read(cache_key)
    if stored.blank? || !stored.is_a?(Hash)
      return render json: {
        error: 'Sesi konfirmasi aksi ini sudah kedaluwarsa atau sudah dijalankan. Silakan minta ulang di chat.'
      }, status: :gone
    end

    if stored[:user_id].to_i != current_user.id.to_i
      return render json: { error: 'Aksi ini bukan milik sesi Anda.' }, status: :forbidden
    end

    # Consume one-time token before executing to prevent double-submit replay
    Rails.cache.delete(cache_key)

    result = execute_confirmed_action!(stored)

    render json: {
      success:       true,
      reply:         result[:reply],
      ticket_id:     result[:ticket_id],
      ticket_number: result[:ticket_number],
    }, status: :ok
  rescue Exceptions::Forbidden => e
    render json: { error: e.message }, status: :forbidden
  rescue Exceptions::UnprocessableContent, ActiveRecord::RecordInvalid => e
    render json: { error: e.message }, status: :unprocessable_entity
  rescue => e
    Rails.logger.error("[AIChatController#confirm_action] #{e.class}: #{e.message}")
    render json: { error: e.message.presence || 'Gagal mengeksekusi aksi pada tiket.' }, status: :unprocessable_entity
  ensure
    UserInfo.current_user_id = nil if defined?(UserInfo)
  end

  # POST /api/v1/ai_chat/cancel_action
  def cancel_action
    action_id = params[:action_id].to_s.strip
    Rails.cache.delete(pending_action_cache_key(action_id)) if action_id.present?

    render json: {
      success: true,
      reply:   'Tindakan dibatalkan. Tidak ada perubahan yang dilakukan pada tiket.'
    }, status: :ok
  end

  private

  def pending_action_cache_key(action_id)
    "ai_pending_action:#{current_user.id}:#{action_id}"
  end

  def store_pending_action(payload)
    action_id = SecureRandom.hex(16)
    Rails.cache.write(
      pending_action_cache_key(action_id),
      payload.merge(user_id: current_user.id, created_at: Time.zone.now.to_i),
      expires_in: PENDING_ACTION_TTL
    )
    action_id
  end

  def available_tools_for_user
    if staff_user?
      [
        {
          type: 'function',
          function: {
            name: 'cari_tiket',
            description: 'Mencari daftar tiket berdasarkan kata kunci judul/nomor, status (new/open/pending/closed), atau prioritas.',
            parameters: {
              type: 'object',
              properties: {
                query:  { type: 'string', description: 'Kata kunci nomor tiket atau judul (opsional).' },
                status: { type: 'string', description: 'Filter status: new, open, pending, atau closed (opsional).' }
              }
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'detail_tiket',
            description: 'Membaca detail lengkap beserta riwayat pesan/percakapan terbaru pada suatu tiket.',
            parameters: {
              type: 'object',
              properties: {
                ticket_number: { type: 'string', description: 'Nomor tiket (contoh: "14005" atau "#14005") atau judul tiket.' }
              },
              required: ['ticket_number']
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'tutup_tiket',
            description: 'Menutup (close) sebuah tiket, dengan opsi sekalian mengirim pesan balasan penutup atau catatan internal.',
            parameters: {
              type: 'object',
              properties: {
                ticket_number: { type: 'string', description: 'Nomor tiket yang akan ditutup (contoh: "14005" atau "#14005").' },
                reply_message: { type: 'string', description: 'Opsional: pesan balasan atau catatan saat menutup tiket.' },
                internal:      { type: 'boolean', description: 'Jika true, pesan disimpan sebagai catatan internal (hanya dilihat sesama agent/admin).' }
              },
              required: ['ticket_number']
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'ubah_tiket',
            description: 'Mengubah properti tiket: status (new, open, pending, closed), prioritas (low/rendah, normal, high/mendesak), group, atau menugaskan agent (owner).',
            parameters: {
              type: 'object',
              properties: {
                ticket_number: { type: 'string', description: 'Nomor tiket yang akan diubah (contoh: "14005").' },
                status:        { type: 'string', description: 'Status baru: new, open, pending, atau closed (opsional).' },
                priority:      { type: 'string', description: 'Prioritas baru: low/rendah, normal, atau high/tinggi/mendesak (opsional).' },
                group:         { type: 'string', description: 'Nama group/unit tujuan (opsional).' },
                owner:         { type: 'string', description: 'Username/nama agent tujuan, atau "saya" untuk menugaskan ke pengguna yang sedang login (opsional).' }
              },
              required: ['ticket_number']
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'balas_tiket',
            description: 'Mengirim pesan balasan ke customer atau menambahkan catatan internal pada tiket.',
            parameters: {
              type: 'object',
              properties: {
                ticket_number: { type: 'string', description: 'Nomor tiket tujuan (contoh: "14005").' },
                message:       { type: 'string', description: 'Isi pesan balasan atau catatan.' },
                internal:      { type: 'boolean', description: 'Set true jika hanya catatan internal antar petugas, false jika balasan ke customer.' }
              },
              required: %w[ticket_number message]
            }
          }
        }
      ]
    else
      [
        {
          type: 'function',
          function: {
            name: 'detail_tiket',
            description: 'Membaca detail dan riwayat percakapan pada tiket milik customer yang sedang login.',
            parameters: {
              type: 'object',
              properties: {
                ticket_number: { type: 'string', description: 'Nomor tiket (contoh: "14005" atau "#14005").' }
              },
              required: ['ticket_number']
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'buat_tiket',
            description: 'Membuat tiket laporan kendala baru untuk customer yang sedang login.',
            parameters: {
              type: 'object',
              properties: {
                title:    { type: 'string', description: 'Judul singkat keluhan/kendala.' },
                body:     { type: 'string', description: 'Deskripsi lengkap kendala yang dialami.' },
                priority: { type: 'string', description: 'Prioritas: rendah, normal, atau tinggi/mendesak (opsional, default normal).' }
              },
              required: %w[title body]
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'balas_tiket_saya',
            description: 'Mengirim pesan balasan tambahan pada tiket milik customer sendiri.',
            parameters: {
              type: 'object',
              properties: {
                ticket_number: { type: 'string', description: 'Nomor tiket milik customer.' },
                message:       { type: 'string', description: 'Isi pesan balasan.' }
              },
              required: %w[ticket_number message]
            }
          }
        }
      ]
    end
  end

  def handle_tool_calls(cfg, payload_messages, ai_res, tools)
    calls = ai_res[:tool_calls]
    read_results = []

    calls.each do |tc|
      fn_name = tc[:name].to_s
      args = tc[:arguments].is_a?(Hash) ? tc[:arguments] : {}

      case fn_name
      when 'cari_tiket'
        read_results << { call: tc, output: run_search_tickets_tool(args) }
      when 'detail_tiket'
        read_results << { call: tc, output: run_ticket_detail_tool(args) }
      when 'tutup_tiket'
        return prepare_close_ticket_action(args)
      when 'ubah_tiket'
        return prepare_update_ticket_action(args)
      when 'balas_tiket'
        return prepare_reply_ticket_action(args, staff_mode: true)
      when 'balas_tiket_saya'
        return prepare_reply_ticket_action(args, staff_mode: false)
      when 'buat_tiket'
        return prepare_create_ticket_action(args)
      else
        read_results << { call: tc, output: "Tool #{fn_name} tidak dikenali." }
      end
    end

    # If only read-only tools were called, feed their outputs back to the LLM for a natural summary
    # Preserve exact raw tool_call objects (including Gemini `extra_content.google.thought_signature`)
    # so follow-up tool responses satisfy thinking-model signature checks.
    assistant_tool_msg = {
      role:       'assistant',
      content:    ai_res[:raw_content],
      tool_calls: calls.map { |tc| tc[:raw_tool_call] }
    }
    assistant_tool_msg[:content] = '' if assistant_tool_msg[:content].nil?

    tool_response_msgs = read_results.map do |item|
      {
        role:         'tool',
        tool_call_id: item[:call][:id],
        name:         item[:call][:name],
        content:      item[:output].to_s
      }
    end

    follow_up = call_openai_compatible(
      cfg,
      payload_messages + [assistant_tool_msg] + tool_response_msgs,
      max_tokens: 2048,
      tools:      tools
    )

    {
      reply:          follow_up[:content].presence || read_results.map { |r| r[:output] }.join("\n\n"),
      pending_action: nil
    }
  end

  def accessible_tickets_scope
    if admin_user?
      Ticket.all
    elsif staff_user?
      group_ids = current_user.respond_to?(:group_ids_access) ? current_user.group_ids_access('read') : []
      Ticket.where(group_id: group_ids)
    else
      Ticket.where(customer_id: current_user.id)
    end
  end

  def resolve_ticket_reference(raw_ref)
    ref = raw_ref.to_s.strip.sub(/\A#/, '').strip
    return [nil, 'Nomor tiket belum disebutkan.'] if ref.blank?

    scope = accessible_tickets_scope.includes(:state, :priority, :group, :customer, :owner)

    by_number = scope.find_by(number: ref)
    return [by_number, nil] if by_number

    if ref.match?(/\A\d+\z/) && ref.length <= 6
      by_id = scope.find_by(id: ref.to_i)
      return [by_id, nil] if by_id
    end

    matches = scope.where('tickets.title ILIKE ?', "%#{SqlHelper.quote_like(ref)}%")
                   .order(updated_at: :desc)
                   .limit(3)
                   .to_a
    return [matches.first, nil] if matches.size == 1

    if matches.size > 1
      list = matches.map { |t| "##{t.number} (\"#{t.title}\")" }.join(', ')
      return [nil, "Ditemukan beberapa tiket yang cocok dengan \"#{ref}\": #{list}. Sebutkan nomor tiket yang dimaksud."]
    end

    [nil, "Tiket **##{ref}** tidak ditemukan atau Anda tidak memiliki akses ke tiket tersebut."]
  end

  def run_search_tickets_tool(args)
    return 'Akses ditolak.' unless staff_user?

    scope = accessible_tickets_scope.includes(:state, :priority, :group, :customer, :owner)
    q = args['query'].to_s.strip.sub(/\A#/, '')
    status = args['status'].to_s.strip.downcase

    if status.present?
      if status.include?('pending')
        scope = scope.joins(:state).where('ticket_states.name ILIKE ?', 'pending%')
      else
        st = resolve_state_by_label(status)
        scope = scope.where(state_id: st.id) if st
      end
    end

    if q.present?
      like = "%#{SqlHelper.quote_like(q)}%"
      scope = scope.where('tickets.number ILIKE ? OR tickets.title ILIKE ?', like, like)
    end

    rows = scope.order(updated_at: :desc).limit(12).map do |t|
      updated = t.updated_at.in_time_zone(app_timezone).strftime('%d %b %Y %H:%M')
      owner_name = (t.owner_id.present? && t.owner_id != 1 ? t.owner&.login : nil) || 'Belum ditugaskan'
      "- ##{t.number} | \"#{t.title}\" | Status: #{t.state&.name} | Prioritas: #{t.priority&.name} | Group: #{t.group&.name} | Customer: #{t.customer&.login} | Agent: #{owner_name} | Update: #{updated}"
    end

    rows.present? ? "Hasil pencarian tiket:\n#{rows.join("\n")}" : 'Tidak ditemukan tiket yang cocok dengan kriteria tersebut.'
  end

  def run_ticket_detail_tool(args)
    ticket, err = resolve_ticket_reference(args['ticket_number'])
    return err if ticket.nil?

    authorize!(ticket, :show?)

    articles_scope = Ticket::Article.where(ticket_id: ticket.id).order(created_at: :asc)
    articles_scope = articles_scope.where(internal: false) unless staff_user?

    recent_articles = articles_scope.last(6).map do |a|
      sender = User.lookup(id: a.created_by_id)
      who = sender ? (sender.fullname.presence || sender.login) : (a.from.presence || 'Pengguna')
      ts = a.created_at.in_time_zone(app_timezone).strftime('%d %b %H:%M')
      plain_body = a.body.to_s.gsub(/<[^>]*>/, ' ').gsub(/\s+/, ' ').strip.slice(0, 280)
      tag = a.internal ? ' [INTERNAL]' : ''
      "  [#{ts}] #{who}#{tag}: #{plain_body}"
    end

    owner_name = (ticket.owner_id.present? && ticket.owner_id != 1 ? ticket.owner&.login : nil) || 'Belum ditugaskan'
    [
      "Detail Tiket ##{ticket.number}:",
      "Judul: #{ticket.title}",
      "Status: #{ticket.state&.name}",
      "Prioritas: #{ticket.priority&.name}",
      "Group: #{ticket.group&.name}",
      "Customer: #{ticket.customer&.fullname.presence || ticket.customer&.login}",
      "Agent: #{owner_name}",
      'Percakapan Terakhir:',
      (recent_articles.presence || ['  (Belum ada pesan)'])
    ].flatten.join("\n")
  end

  def prepare_close_ticket_action(args)
    unless staff_user?
      return { reply: 'Maaf, hanya Agent atau Administrator yang dapat menutup tiket.', pending_action: nil }
    end

    ticket, err = resolve_ticket_reference(args['ticket_number'])
    return { reply: err, pending_action: nil } if ticket.nil?

    closed_state = Ticket::State.find_by(name: 'closed')
    reply_msg = args['reply_message'].to_s.strip
    internal = ActiveModel::Type::Boolean.new.cast(args['internal']) == true

    if ticket.state_id == closed_state&.id && reply_msg.blank?
      return {
        reply:          "Tiket **##{ticket.number}** (*#{ticket.title}*) saat ini sudah berstatus **closed**.",
        pending_action: nil
      }
    end

    details = [
      { label: 'Tiket', value: "##{ticket.number} — #{ticket.title}" },
      { label: 'Perubahan Status', value: "#{ticket.state&.name} → closed" }
    ]
    if reply_msg.present?
      details << {
        label: internal ? 'Catatan Internal' : 'Pesan Penutup',
        value: reply_msg.slice(0, 240)
      }
    end

    action_id = store_pending_action(
      type:          'close_ticket',
      ticket_id:     ticket.id,
      ticket_number: ticket.number,
      reply_message: reply_msg.presence,
      internal:      internal
    )

    {
      reply: "Saya siap menutup tiket **##{ticket.number}** (*#{ticket.title}*). Silakan konfirmasi tindakan di bawah ini:",
      pending_action: {
        id:            action_id,
        action_type:   'close_ticket',
        title:         "Tutup Tiket ##{ticket.number}",
        confirm_label: 'Ya, Tutup Tiket',
        details:       details
      }
    }
  end

  def prepare_update_ticket_action(args)
    unless staff_user?
      return { reply: 'Maaf, hanya Agent atau Administrator yang dapat mengubah properti tiket.', pending_action: nil }
    end

    ticket, err = resolve_ticket_reference(args['ticket_number'])
    return { reply: err, pending_action: nil } if ticket.nil?

    changes = {}
    details = [{ label: 'Tiket', value: "##{ticket.number} — #{ticket.title}" }]

    if args['status'].present?
      st = resolve_state_by_label(args['status'])
      if st.nil?
        return { reply: "Status \"#{args['status']}\" tidak dikenali. Gunakan: `new`, `open`, `pending`, atau `closed`.", pending_action: nil }
      end
      if st.id != ticket.state_id
        changes[:state_id] = st.id
        details << { label: 'Status', value: "#{ticket.state&.name} → #{st.name}" }
      end
    end

    if args['priority'].present?
      pr = resolve_priority_by_label(args['priority'])
      if pr.nil?
        return { reply: "Prioritas \"#{args['priority']}\" tidak dikenali. Gunakan: `rendah`, `normal`, atau `tinggi`/`mendesak`.", pending_action: nil }
      end
      if pr.id != ticket.priority_id
        changes[:priority_id] = pr.id
        details << { label: 'Prioritas', value: "#{ticket.priority&.name} → #{pr.name}" }
      end
    end

    if args['group'].present?
      grp = resolve_group_by_label(args['group'])
      if grp.nil?
        available = Group.where(active: true).pluck(:name).join(', ')
        return { reply: "Group \"#{args['group']}\" tidak ditemukan. Group yang tersedia: #{available}.", pending_action: nil }
      end
      if grp.id != ticket.group_id
        changes[:group_id] = grp.id
        details << { label: 'Group', value: "#{ticket.group&.name} → #{grp.name}" }
      end
    end

    if args['owner'].present?
      ag = resolve_agent_by_label(args['owner'])
      if ag.nil?
        return { reply: "Agent/petugas \"#{args['owner']}\" tidak ditemukan.", pending_action: nil }
      end
      if ag.id != ticket.owner_id
        old_owner = (ticket.owner_id.present? && ticket.owner_id != 1 ? ticket.owner&.login : 'Belum ditugaskan')
        changes[:owner_id] = ag.id
        details << { label: 'Agent', value: "#{old_owner} → #{ag.login}" }
      end
    end

    if changes.empty?
      return {
        reply:          "Tiket **##{ticket.number}** sudah sesuai dengan pengaturan yang Anda minta, tidak ada perubahan yang diperlukan.",
        pending_action: nil
      }
    end

    action_id = store_pending_action(
      type:          'update_ticket',
      ticket_id:     ticket.id,
      ticket_number: ticket.number,
      changes:       changes
    )

    {
      reply: "Berikut perubahan yang akan diterapkan pada tiket **##{ticket.number}**. Silakan konfirmasi:",
      pending_action: {
        id:            action_id,
        action_type:   'update_ticket',
        title:         "Perbarui Tiket ##{ticket.number}",
        confirm_label: 'Ya, Simpan Perubahan',
        details:       details
      }
    }
  end

  def prepare_reply_ticket_action(args, staff_mode:)
    if staff_mode && !staff_user?
      return { reply: 'Maaf, aksi ini hanya untuk petugas.', pending_action: nil }
    end

    ticket, err = resolve_ticket_reference(args['ticket_number'])
    return { reply: err, pending_action: nil } if ticket.nil?

    message = args['message'].to_s.strip
    if message.blank?
      return { reply: 'Isi pesan balasan tidak boleh kosong.', pending_action: nil }
    end

    internal = staff_mode ? (ActiveModel::Type::Boolean.new.cast(args['internal']) == true) : false

    action_id = store_pending_action(
      type:          'reply_ticket',
      ticket_id:     ticket.id,
      ticket_number: ticket.number,
      message:       message.slice(0, 4000),
      internal:      internal
    )

    details = [
      { label: 'Tiket', value: "##{ticket.number} — #{ticket.title}" },
      { label: 'Jenis Pesan', value: internal ? 'Catatan Internal (Hanya Staff)' : 'Balasan Tiket' },
      { label: 'Isi Pesan', value: message.slice(0, 280) }
    ]

    {
      reply: "Saya telah menyiapkan #{internal ? 'catatan internal' : 'balasan'} untuk tiket **##{ticket.number}**. Silakan konfirmasi pengiriman:",
      pending_action: {
        id:            action_id,
        action_type:   'reply_ticket',
        title:         "#{internal ? 'Catatan Internal' : 'Kirim Balasan'} ##{ticket.number}",
        confirm_label: 'Ya, Kirim Pesan',
        details:       details
      }
    }
  end

  def prepare_create_ticket_action(args)
    if staff_user?
      return {
        reply:          'Sesuai aturan operasional portal, akun Agent & Administrator melayani tiket masuk dan tidak membuat tiket keluhan baru.',
        pending_action: nil
      }
    end

    title = args['title'].to_s.strip.slice(0, 160)
    body  = args['body'].to_s.strip.slice(0, 4000)
    if title.blank? || body.blank?
      return { reply: 'Judul dan deskripsi kendala wajib diisi untuk membuat tiket baru.', pending_action: nil }
    end

    pr = resolve_priority_by_label(args['priority'].presence || 'normal') ||
         Ticket::Priority.where(active: true).find_by(default_create: true) ||
         Ticket::Priority.where(active: true).first
    grp = Group.where(active: true).order(:id).first

    action_id = store_pending_action(
      type:        'create_ticket',
      title:       title,
      body:        body,
      priority_id: pr&.id,
      group_id:    grp&.id || 1
    )

    {
      reply: 'Saya telah menyiapkan draf laporan tiket baru Anda. Silakan periksa dan konfirmasi untuk mengirim:',
      pending_action: {
        id:            action_id,
        action_type:   'create_ticket',
        title:         'Buat Tiket Laporan Baru',
        confirm_label: 'Ya, Buat Tiket',
        details:       [
          { label: 'Judul', value: title },
          { label: 'Prioritas', value: pr&.name || 'normal' },
          { label: 'Deskripsi', value: body.slice(0, 260) }
        ]
      }
    }
  end

  def execute_confirmed_action!(stored)
    UserInfo.current_user_id = current_user.id

    case stored[:type].to_s
    when 'close_ticket'
      raise Exceptions::Forbidden, 'Hanya Agent atau Administrator yang dapat menutup tiket.' unless staff_user?

      ticket = Ticket.find_by(id: stored[:ticket_id])
      raise Exceptions::UnprocessableContent, 'Tiket tidak ditemukan.' unless ticket
      authorize!(ticket, :update?)

      closed_state = Ticket::State.find_by!(name: 'closed')

      ActiveRecord::Base.transaction do
        if stored[:reply_message].present?
          create_portal_article!(
            ticket:   ticket,
            body:     stored[:reply_message],
            internal: stored[:internal] == true
          )
        end

        ticket.state_id = closed_state.id
        if ticket.owner_id.blank? || ticket.owner_id == 1
          ticket.owner_id = current_user.id
        end
        ticket.save!
      end

      note_info = stored[:reply_message].present? ? ' beserta pesan penutup' : ''
      {
        reply:         "Selesai! Tiket **##{ticket.number}** (*#{ticket.title}*) berhasil ditutup#{note_info}.",
        ticket_id:     ticket.id,
        ticket_number: ticket.number
      }

    when 'update_ticket'
      raise Exceptions::Forbidden, 'Hanya Agent atau Administrator yang dapat mengubah properti tiket.' unless staff_user?

      ticket = Ticket.find_by(id: stored[:ticket_id])
      raise Exceptions::UnprocessableContent, 'Tiket tidak ditemukan.' unless ticket
      authorize!(ticket, :update?)

      changes = (stored[:changes] || {}).symbolize_keys.slice(:state_id, :priority_id, :group_id, :owner_id)
      if changes[:group_id].present? && !admin_user?
        unless current_user.respond_to?(:group_access?) && current_user.group_access?(changes[:group_id], 'change')
          raise Exceptions::Forbidden, 'Anda tidak memiliki akses untuk memindahkan tiket ke group tujuan tersebut.'
        end
      end
      ActiveRecord::Base.transaction do
        changes.each { |k, v| ticket.public_send("#{k}=", v) }
        closed_state = Ticket::State.find_by(name: 'closed')
        if closed_state && ticket.state_id == closed_state.id && (ticket.owner_id.blank? || ticket.owner_id == 1)
          ticket.owner_id = current_user.id
        end
        ticket.save!
      end

      ticket.reload
      {
        reply:         "Berhasil! Tiket **##{ticket.number}** diperbarui (Status: **#{ticket.state&.name}**, Prioritas: **#{ticket.priority&.name}**, Group: **#{ticket.group&.name}**).",
        ticket_id:     ticket.id,
        ticket_number: ticket.number
      }

    when 'reply_ticket'
      ticket = Ticket.find_by(id: stored[:ticket_id])
      raise Exceptions::UnprocessableContent, 'Tiket tidak ditemukan.' unless ticket

      authorize!(ticket, :show?)
      if staff_user? && !admin_user?
        authorize!(ticket, :update?)
      elsif !staff_user? && ticket.customer_id != current_user.id
        raise Exceptions::Forbidden, 'Anda tidak memiliki akses ke tiket ini.'
      end

      internal = staff_user? ? (stored[:internal] == true) : false

      ActiveRecord::Base.transaction do
        create_portal_article!(
          ticket:   ticket,
          body:     stored[:message],
          internal: internal
        )
        if staff_user? && (ticket.owner_id.blank? || ticket.owner_id == 1)
          ticket.update!(owner_id: current_user.id)
        end
      end

      {
        reply:         "#{internal ? 'Catatan internal' : 'Balasan'} pada tiket **##{ticket.number}** (*#{ticket.title}*) berhasil dikirim.",
        ticket_id:     ticket.id,
        ticket_number: ticket.number
      }

    when 'create_ticket'
      raise Exceptions::Forbidden, 'Agent & Administrator tidak membuat tiket keluhan baru.' if staff_user?

      default_state = Ticket::State.find_by(default_create: true) || Ticket::State.find_by(name: 'new')
      default_prio  = Ticket::Priority.find_by(id: stored[:priority_id]) ||
                      Ticket::Priority.find_by(default_create: true) ||
                      Ticket::Priority.first
      group         = Group.find_by(id: stored[:group_id], active: true) || Group.where(active: true).first

      ticket = nil
      ActiveRecord::Base.transaction do
        ticket = Ticket.create!(
          title:       stored[:title],
          group_id:    group.id,
          customer_id: current_user.id,
          state_id:    default_state.id,
          priority_id: default_prio.id
        )
        create_portal_article!(
          ticket:   ticket,
          body:     stored[:body],
          subject:  stored[:title],
          internal: false
        )
      end

      {
        reply:         "Tiket baru **##{ticket.number}** (*#{ticket.title}*) berhasil dibuat dan sudah masuk ke antrean tim layanan.",
        ticket_id:     ticket.id,
        ticket_number: ticket.number
      }
    else
      raise Exceptions::UnprocessableContent, 'Jenis aksi tidak dikenali.'
    end
  end

  def create_portal_article!(ticket:, body:, internal: false, subject: nil)
    sender_name = staff_user? ? 'Agent' : 'Customer'
    sender = Ticket::Article::Sender.lookup(name: sender_name)
    type   = Ticket::Article::Type.lookup(name: 'note')

    Ticket::Article.create!(
      ticket_id:    ticket.id,
      type_id:      type.id,
      sender_id:    sender.id,
      subject:      subject,
      body:         body.to_s.strip,
      content_type: 'text/plain',
      internal:     staff_user? ? internal : false
    )
  end

  def resolve_state_by_label(raw)
    s = raw.to_s.strip.downcase
    return nil if s.blank?

    target = if %w[closed close tutup selesai ditutup].include?(s)
               'closed'
             elsif %w[open buka aktif proses diproses].include?(s)
               'open'
             elsif %w[new baru].include?(s)
               'new'
             elsif s.include?('pending') || %w[tunda menunggu].include?(s)
               'pending reminder'
             else
               s
             end

    Ticket::State.where(active: true).find_by('LOWER(name) = ?', target) ||
      Ticket::State.where(active: true).where('name ILIKE ?', "%#{SqlHelper.quote_like(target)}%").first
  end

  def resolve_priority_by_label(raw)
    p = raw.to_s.strip.downcase
    return nil if p.blank?

    active = Ticket::Priority.where(active: true).order(:id).to_a
    if %w[low rendah 1].include?(p) || p.include?('low') || p.include?('rendah')
      active.find { |x| x.name.downcase.include?('low') } || active.first
    elsif %w[high tinggi mendesak urgent darurat 3].include?(p) || p.include?('high') || p.include?('mendesak')
      active.find { |x| x.name.downcase.include?('high') } || active.last
    elsif %w[normal sedang biasa 2].include?(p) || p.include?('normal')
      active.find { |x| x.name.downcase.include?('normal') } || active[1] || active.first
    else
      active.find { |x| x.name.downcase == p }
    end
  end

  def resolve_group_by_label(raw)
    g = raw.to_s.strip
    return nil if g.blank?

    Group.where(active: true).find_by('LOWER(name) = ?', g.downcase) ||
      Group.where(active: true).where('name ILIKE ?', "%#{SqlHelper.quote_like(g)}%").first
  end

  def resolve_agent_by_label(raw)
    q = raw.to_s.strip
    return nil if q.blank?
    return current_user if %w[saya aku me self sendiri].include?(q.downcase)

    staff_scope = User.where(active: true).joins(:roles).where(roles: { name: %w[Admin Agent] }).distinct
    exact = staff_scope.find_by('LOWER(login) = ? OR LOWER(email) = ?', q.downcase, q.downcase)
    return exact if exact

    like = "%#{SqlHelper.quote_like(q)}%"
    staff_scope.where("login ILIKE ? OR firstname ILIKE ? OR lastname ILIKE ? OR CONCAT(firstname, ' ', lastname) ILIKE ?", like, like, like, like).first
  end

  def load_config
    raw = Setting.get(SETTING_NAME)
    stored = raw.is_a?(Hash) ? raw.stringify_keys : {}
    cfg = DEFAULT_CONFIG.merge(stored)
    cfg['api_key'] = decrypt_api_key(cfg['api_key'])
    cfg
  rescue
    DEFAULT_CONFIG.dup
  end

  def save_config!(cfg)
    to_store = cfg.dup
    to_store['api_key'] = encrypt_api_key(to_store['api_key']) if to_store['api_key'].present?

    setting = Setting.find_by(name: SETTING_NAME)
    if setting
      setting.state_current = { value: to_store }
      setting.skip_validate = true
      setting.save!
      Setting.set(SETTING_NAME, to_store)
    else
      s = Setting.new(
        title:         'AI Assistant Configuration',
        name:          SETTING_NAME,
        area:          'Custom::AiAssistant',
        description:   'Configuration for the floating AI chatbot widget (OpenAI-compatible endpoint).',
        options:       {},
        state_initial: { value: DEFAULT_CONFIG },
        state_current: { value: to_store },
        preferences:   { permission: ['admin'] },
        frontend:      false
      )
      s.skip_validate = true
      s.save!
    end
  end

  def api_key_encryptor
    secret = Rails.application.secret_key_base.to_s
    raise 'secret_key_base tidak tersedia untuk enkripsi API key.' if secret.blank?

    key = ActiveSupport::KeyGenerator.new(secret).generate_key('brisk_ai_api_key_v1', 32)
    ActiveSupport::MessageEncryptor.new(key)
  end

  def encrypt_api_key(plain)
    value = plain.to_s.strip
    return '' if value.blank?
    return value if value.start_with?(ENCRYPTED_KEY_PREFIX)

    "#{ENCRYPTED_KEY_PREFIX}#{api_key_encryptor.encrypt_and_sign(value)}"
  end

  def decrypt_api_key(stored)
    value = stored.to_s
    return '' if value.blank?
    return value unless value.start_with?(ENCRYPTED_KEY_PREFIX)

    api_key_encryptor.decrypt_and_verify(value.delete_prefix(ENCRYPTED_KEY_PREFIX)).to_s
  rescue ActiveSupport::MessageEncryptor::InvalidMessage, ActiveSupport::MessageVerifier::InvalidSignature
    ''
  end

  def validate_ai_endpoint_url!(raw_url)
    uri = URI.parse(raw_url.to_s.strip)
    host = uri.host.to_s.downcase
    raise Exceptions::UnprocessableContent, 'Base URL endpoint AI tidak valid.' if host.blank?

    allowed_hosts = ENV['BRISK_AI_ALLOWED_HOSTS'].to_s.split(',').map { |h| h.strip.downcase }.reject(&:blank?)
    if allowed_hosts.include?(host)
      unless %w[http https].include?(uri.scheme)
        raise Exceptions::UnprocessableContent, 'Skema URL endpoint AI harus http atau https.'
      end
      return true
    end

    unless uri.scheme == 'https'
      raise Exceptions::UnprocessableContent, 'Base URL endpoint AI publik wajib menggunakan HTTPS. Untuk host lokal, daftarkan melalui BRISK_AI_ALLOWED_HOSTS.'
    end

    addresses = begin
      [IPAddr.new(host)]
    rescue IPAddr::InvalidAddressError
      Resolv.getaddresses(host).filter_map do |addr|
        IPAddr.new(addr) rescue nil
      end
    end

    if addresses.empty?
      raise Exceptions::UnprocessableContent, 'Host endpoint AI tidak dapat di-resolve.'
    end

    blocked_ranges = [
      IPAddr.new('0.0.0.0/8'),
      IPAddr.new('127.0.0.0/8'),
      IPAddr.new('10.0.0.0/8'),
      IPAddr.new('172.16.0.0/12'),
      IPAddr.new('192.168.0.0/16'),
      IPAddr.new('169.254.0.0/16'),
      IPAddr.new('::1/128'),
      IPAddr.new('::/128'),
      IPAddr.new('fc00::/7'),
      IPAddr.new('fe80::/10')
    ]

    if addresses.any? { |ip| blocked_ranges.any? { |range| range.include?(ip) } }
      raise Exceptions::UnprocessableContent, 'Base URL endpoint AI tidak diizinkan mengarah ke alamat IP privat, loopback, atau metadata internal.'
    end

    true
  rescue URI::InvalidURIError
    raise Exceptions::UnprocessableContent, 'Format Base URL endpoint AI tidak valid.'
  end

  def normalize_base_url(raw)
    url = raw.to_s.strip.sub(%r{/+\z}, '')
    url.sub(%r{/chat/completions\z}i, '')
  end

  def local_endpoint?(base_url)
    return false if base_url.blank?

    uri = URI.parse(base_url)
    host = uri.host.to_s.downcase
    %w[localhost 127.0.0.1 host.docker.internal].include?(host) || host.start_with?('192.168.', '10.', '172.')
  rescue URI::InvalidURIError
    false
  end

  def mask_key(key)
    return '' if key.blank?
    return '****' if key.length <= 8

    "#{key[0, 4]}••••#{key[-4, 4]}"
  end

  def admin_user?
    current_user.roles.where(name: 'Admin').any? ||
      (current_user.respond_to?(:permissions?) && current_user.permissions?('admin'))
  end

  def staff_user?
    current_user.roles.where(name: %w[Admin Agent]).any? ||
      (current_user.respond_to?(:permissions?) && (current_user.permissions?('ticket.agent') || current_user.permissions?('admin')))
  end

  def allowed_for_user?(cfg)
    return true if staff_user?

    cfg['allow_customers'] != false
  end

  def authorize_admin!
    is_admin = current_user.roles.where(name: 'Admin').any? ||
               (current_user.respond_to?(:permissions?) && current_user.permissions?('admin'))
    return if is_admin

    render json: { error: 'Akses ditolak. Hanya Administrator yang dapat mengelola konfigurasi AI.' }, status: :forbidden
  end

  def app_timezone
    @app_timezone ||= begin
      tz = current_user&.preferences&.dig(:timezone) if current_user.respond_to?(:preferences) && current_user.preferences.is_a?(Hash)
      tz.presence || Setting.get('timezone_default').presence || 'Asia/Jakarta'
    rescue
      'Asia/Jakarta'
    end
  end

  def build_live_context
    now_str = Time.zone.now.in_time_zone(app_timezone).strftime('%d %b %Y, %H:%M')
    app_name = begin
      b = Setting.get('brisk_branding')
      (b.is_a?(Hash) ? (b['app_name'] || b[:app_name]) : nil).presence || 'Brisk Helpdesk'
    rescue
      'Brisk Helpdesk'
    end

    if staff_user?
      role_label = admin_user? ? 'Admin' : 'Agent'
      scoped_tickets = accessible_tickets_scope
      state_counts = scoped_tickets.joins(:state).group('ticket_states.name').count
      total_count  = state_counts.values.sum
      closed_count = state_counts['closed'].to_i
      open_count   = total_count - closed_count
      groups_list  = Group.where(active: true).pluck(:name).join(', ')

      recent_tickets = scoped_tickets.includes(:state, :priority, :group, :customer, :owner)
                             .order(updated_at: :desc)
                             .limit(10)
                             .map do |t|
                               updated = t.updated_at.in_time_zone(app_timezone).strftime('%d %b %Y %H:%M')
                               owner_name = (t.owner_id.present? && t.owner_id != 1 ? t.owner&.login : nil) || 'Belum ditugaskan'
                               "- ##{t.number} | \"#{t.title}\" | Status: #{t.state&.name} | Prioritas: #{t.priority&.name} | Group: #{t.group&.name} | Customer: #{t.customer&.login} | Agent: #{owner_name} | Update: #{updated}"
                             end

      avg_rating = current_user.respond_to?(:average_rating) ? current_user.average_rating.to_f.round(2) : 0.0
      total_rev  = current_user.respond_to?(:total_ratings) ? current_user.total_ratings.to_i : 0

      lines = [
        "Aplikasi: #{app_name}",
        "Waktu Server: #{now_str} (#{app_timezone})",
        "User Login: #{current_user.fullname.presence || current_user.login} (Login: #{current_user.login}, Role: #{role_label})",
        "Group Aktif: #{groups_list.presence || '-'}",
        "Ringkasan Tiket: Total=#{total_count}, Aktif/Belum Selesai=#{open_count}, Closed=#{closed_count}",
        "Rincian Status: #{state_counts.map { |k, v| "#{k}: #{v}" }.join(', ').presence || 'belum ada tiket'}",
        "Rating Saya: #{avg_rating}/5.0 dari #{total_rev} ulasan",
        '',
        'Daftar 10 Tiket Terbaru:',
        recent_tickets.presence || ['- Belum ada tiket tercatat.']
      ]
      lines.flatten.join("\n")
    else
      my_scope = Ticket.where(customer_id: current_user.id)
      state_counts = my_scope.joins(:state).group('ticket_states.name').count
      total_count  = state_counts.values.sum
      closed_count = state_counts['closed'].to_i
      open_count   = total_count - closed_count

      my_tickets = my_scope.includes(:state, :priority, :group)
                           .order(updated_at: :desc)
                           .limit(8)
                           .map do |t|
                             updated = t.updated_at.in_time_zone(app_timezone).strftime('%d %b %Y %H:%M')
                             "- ##{t.number} | \"#{t.title}\" | Status: #{t.state&.name} | Prioritas: #{t.priority&.name} | Group: #{t.group&.name} | Update: #{updated}"
                           end

      lines = [
        "Aplikasi: #{app_name}",
        "Waktu Server: #{now_str} (#{app_timezone})",
        "User Login: #{current_user.fullname.presence || current_user.login} (Role: Customer)",
        'Catatan Keamanan: Hanya tampilkan informasi tiket milik customer ini saja.',
        "Ringkasan Tiket Saya: Total=#{total_count}, Sedang Diproses=#{open_count}, Selesai=#{closed_count}",
        '',
        'Daftar Tiket Saya:',
        my_tickets.presence || ['- Anda belum memiliki tiket.']
      ]
      lines.flatten.join("\n")
    end
  end

  def call_openai_compatible(cfg, messages, max_tokens: 800, tools: nil, retried_without_tools: false)
    validate_ai_endpoint_url!(cfg['base_url'])
    endpoint = "#{normalize_base_url(cfg['base_url'])}/chat/completions"
    uri = URI.parse(endpoint)

    unless %w[http https].include?(uri.scheme)
      raise "URL endpoint AI tidak valid: #{endpoint}"
    end

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == 'https'
    http.open_timeout = 10
    http.read_timeout = 45

    req = Net::HTTP::Post.new(uri.request_uri)
    req['Content-Type'] = 'application/json'
    req['Accept']       = 'application/json'
    req['Authorization'] = "Bearer #{cfg['api_key']}" if cfg['api_key'].present?

    body = {
      model:       cfg['model'],
      messages:    messages,
      temperature: cfg['temperature'].to_f,
      max_tokens:  max_tokens,
    }
    if tools.present? && !retried_without_tools
      body[:tools]       = tools
      body[:tool_choice] = 'auto'
    end
    req.body = body.to_json

    response = http.request(req)
    parsed = JSON.parse(response.body) rescue nil

    unless response.is_a?(Net::HTTPSuccess)
      err_msg = if parsed.is_a?(Hash)
                  parsed.dig('error', 'message') ||
                    (parsed['error'].is_a?(String) ? parsed['error'] : nil) ||
                    parsed['message']
                elsif parsed.is_a?(Array) && parsed.first.is_a?(Hash)
                  parsed.first.dig('error', 'message')
                end

      # Graceful fallback if a custom/local model does not support OpenAI tool calling
      if tools.present? && !retried_without_tools && response.code.to_i == 400 && err_msg.to_s.match?(/tool|function/i)
        return call_openai_compatible(cfg, messages, max_tokens: max_tokens, tools: nil, retried_without_tools: true)
      end

      raise(err_msg.presence || "Provider AI mengembalikan HTTP #{response.code}.")
    end

    msg_obj = parsed&.dig('choices', 0, 'message') || {}
    raw_tool_calls = Array(msg_obj['tool_calls'])

    parsed_tool_calls = raw_tool_calls.filter_map do |tc|
      next unless tc.is_a?(Hash)

      fn = tc['function'] || {}
      name = fn['name'].to_s.strip
      next if name.blank?

      raw_args = fn['arguments'].is_a?(String) ? fn['arguments'] : (fn['arguments'] || {}).to_json
      parsed_args = if fn['arguments'].is_a?(Hash)
                      fn['arguments']
                    else
                      JSON.parse(raw_args) rescue {}
                    end

      call_id = tc['id'].presence || "call_#{SecureRandom.hex(6)}"
      raw_tc = tc.deep_dup
      raw_tc['id'] = call_id
      raw_tc['type'] ||= 'function'
      raw_tc['function'] = (raw_tc['function'] || {}).merge('name' => name, 'arguments' => raw_args)

      {
        id:            call_id,
        name:          name,
        arguments:     parsed_args,
        raw_arguments: raw_args,
        raw_tool_call: raw_tc,
      }
    end

    content = msg_obj['content']
    if content.is_a?(Array)
      content = content.filter_map { |part| part.is_a?(Hash) ? part['text'] : part.to_s }.join
    end
    reply = content.to_s.strip

    if parsed_tool_calls.empty? && reply.blank?
      raise 'Model AI mengembalikan jawaban kosong.'
    end

    {
      content:     reply,
      raw_content: msg_obj['content'],
      tool_calls:  parsed_tool_calls,
    }
  rescue Errno::ECONNREFUSED, Errno::EHOSTUNREACH, SocketError => e
    Rails.logger.warn("[AIChatController] connection error to #{uri&.host}:#{uri&.port}: #{e.class}: #{e.message}")
    raise 'Tidak dapat terhubung ke endpoint AI. Periksa URL dan koneksi jaringan.'
  rescue Net::OpenTimeout, Net::ReadTimeout
    raise 'Waktu tunggu respon dari endpoint AI habis (timeout).'
  end
end
