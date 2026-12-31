# Inject custom concerns, associations, and session guards into core Zammad models
# at runtime without overriding upstream app/models/ticket.rb or app/models/user.rb.
Rails.application.config.to_prepare do
  if defined?(Ticket) && defined?(Ticket::SetsCloseTime)
    Ticket.include(Ticket::SetsCloseTime) unless Ticket.included_modules.include?(Ticket::SetsCloseTime)
    Ticket.include(Ticket::TriggersRating) unless Ticket.included_modules.include?(Ticket::TriggersRating)
    Ticket.has_many(:ratings, class_name: 'TicketRating', dependent: :destroy) unless Ticket.reflect_on_association(:ratings)

    unless defined?(Ticket::ResolvedOwnerSerialization)
      module Ticket::ResolvedOwnerSerialization
        def attributes_with_association_names(empty_keys: false)
          attrs = super
          if (attrs['owner'].blank? || attrs['owner'] == '-') && respond_to?(:resolved_handler_user)
            handler = resolved_handler_user
            if handler
              attrs['owner'] = handler.login
              attrs['handled_by'] = handler.login
              attrs['handled_by_name'] = handler.fullname.presence || handler.login
            end
          end
          attrs
        end
      end
    end

    Ticket.prepend(Ticket::ResolvedOwnerSerialization) unless Ticket.ancestors.include?(Ticket::ResolvedOwnerSerialization)
  end

  if defined?(User) && defined?(TicketRating)
    User.has_many(:received_ratings, class_name: 'TicketRating', foreign_key: :agent_id, dependent: :destroy) unless User.reflect_on_association(:received_ratings)
    User.has_many(:given_ratings, class_name: 'TicketRating', foreign_key: :customer_id, dependent: :destroy) unless User.reflect_on_association(:given_ratings)
  end

  if defined?(SessionsController)
    require_dependency Rails.root.join('lib/single_session_enforcement.rb').to_s
    unless SessionsController.ancestors.include?(SingleSessionEnforcement)
      SessionsController.prepend(SingleSessionEnforcement)
    end
    if defined?(ApplicationController) && !ApplicationController.ancestors.include?(SingleSessionEnforcement::RequestGuard)
      ApplicationController.prepend(SingleSessionEnforcement::RequestGuard)
    end
  end

  if defined?(Setting)
    begin
      if ActiveRecord::Base.connection.data_source_exists?('settings') && !Setting.exists?(name: 'brisk_branding')
        s = Setting.new(
          title:         'Portal Branding Configuration',
          name:          'brisk_branding',
          area:          'Custom::Branding',
          description:   'Visual branding, logo, theme palette, and login customization for the web portal.',
          options:       {},
          state_initial: { value: {} },
          state_current: { value: {} },
          preferences:   { permission: ['admin.branding'] },
          frontend:      true
        )
        s.skip_validate = true
        s.save!
      end
      if ActiveRecord::Base.connection.data_source_exists?('settings') && !Setting.exists?(name: 'brisk_ai_assistant')
        ai_s = Setting.new(
          title:         'AI Assistant Configuration',
          name:          'brisk_ai_assistant',
          area:          'Custom::AiAssistant',
          description:   'Configuration for the floating AI chatbot widget (OpenAI-compatible endpoint).',
          options:       {},
          state_initial: { value: {} },
          state_current: { value: {} },
          preferences:   { permission: ['admin'] },
          frontend:      false
        )
        ai_s.skip_validate = true
        ai_s.save!
      end
    rescue ActiveRecord::NoDatabaseError, ActiveRecord::StatementInvalid => e
      Rails.logger.warn("[BriskBranding] Deferred setting registration: #{e.message}")
    end
  end

  if !defined?(TelegramLocalPolling)
    module TelegramLocalPolling
      PLACEHOLDER_HOSTS = %w[
        zammad.example.com
        example.com
        example.org
        example.net
        localhost
      ].freeze

      def self.public_https_url?(raw_url)
        return false if raw_url.blank?

        require 'uri'
        require 'ipaddr'

        uri = URI.parse(raw_url.to_s)
        return false unless uri.scheme&.downcase == 'https'

        host = uri.host&.downcase&.strip
        return false if host.blank?
        return false if PLACEHOLDER_HOSTS.include?(host)
        return false if host.end_with?('.example.com', '.example.org', '.example.net', '.localhost', '.local', '.test')

        begin
          ip = IPAddr.new(host)
          return false if ip.loopback? || ip.private? || ip.link_local? || ip.to_s == '0.0.0.0'
        rescue IPAddr::InvalidAddressError
          # Regular domain name — allowed
        end

        true
      rescue URI::InvalidURIError
        false
      end

      def self.clear_webhook!(token)
        require 'telegram/bot'
        Telegram::Bot::Client.run(token) do |bot|
          bot.api.deleteWebhook(drop_pending_updates: false)
        end
      rescue => e
        Rails.logger.warn("[TelegramLocalPolling] deleteWebhook skipped: #{e.message}")
      end

      def self.create_or_update_channel(token, params, channel = nil)
        require 'telegram/bot'
        clean_token = token.to_s.strip
        if clean_token.blank? && channel&.options&.[](:api_token).present?
          clean_token = channel.options[:api_token].to_s.strip
        end
        raise Exceptions::UnprocessableContent, 'API Token Telegram wajib diisi.' if clean_token.blank?

        bot = TelegramHelper.check_token(clean_token)

        if !channel && TelegramHelper.bot_duplicate?(bot.id)
          raise Exceptions::UnprocessableContent, 'Bot ini sudah terdaftar.'
        end

        if params[:group_id].blank?
          raise Exceptions::UnprocessableContent, "The required parameter 'group_id' is missing."
        end

        group = Group.find_by(id: params[:group_id])
        raise Exceptions::UnprocessableContent, "The required parameter 'group_id' is invalid." unless group

        callback_token = if Rails.env.test?
                           'callback_token'
                         else
                           SecureRandom.urlsafe_base64(32)
                         end

        callback_url = "#{Setting.get('http_type')}://#{Setting.get('fqdn')}/api/v1/channels_telegram_webhook/#{callback_token}?bid=#{bot.id}"
        use_webhook = public_https_url?(callback_url)

        if use_webhook
          TelegramHelper.set_webhook(clean_token, callback_url)
          mode = 'webhook'
        else
          clear_webhook!(clean_token)
          mode = 'polling'
          Rails.logger.info("[TelegramLocalPolling] Using local long-polling mode for @#{bot.username} (FQDN=#{Setting.get('fqdn')})")
        end

        channel ||= TelegramHelper.bot_by_bot_id(bot.id) || Channel.new
        channel.area = 'Telegram::Bot'
        channel.options = {
          bot: {
            id:         bot.id,
            username:   bot.username,
            first_name: bot.first_name,
            last_name:  bot.last_name,
          },
          mode:           mode,
          callback_token: callback_token,
          callback_url:   callback_url,
          api_token:      clean_token,
          welcome:        params[:welcome],
          goodbye:        params[:goodbye],
        }
        channel.group_id = group.id
        channel.active = true
        channel.save!
        channel
      end

      def self.dispatch_update(raw_update, channel)
        require 'json'
        payload = JSON.parse(raw_update.to_json).with_indifferent_access
        bot_id = channel.options.dig(:bot, :id)
        payload['bid'] = bot_id.to_s if bot_id.present?

        if payload[:callback_query].present?
          data = payload.dig(:callback_query, :data).to_s
          if data.start_with?('rate:') || data.start_with?('rate_skip:')
            TelegramRatingHandler.handle_callback(payload[:callback_query], channel)
            return
          end
        end

        if payload[:message].present?
          return if TelegramRatingHandler.handle_message(payload[:message], channel)
        end

        TelegramHelper.new(channel.options[:api_token]).to_group(payload, channel.group_id, channel)
      rescue => e
        Rails.logger.error("[TelegramLocalPolling] dispatch error for channel ##{channel.id}: #{e.class}: #{e.message}")
      ensure
        UserInfo.current_user_id = nil if defined?(UserInfo)
      end

      def self.poll_once
        require 'telegram/bot'
        polling_channels = Channel.where(area: 'Telegram::Bot', active: true).select do |ch|
          ch.options.is_a?(Hash) &&
            ch.options[:api_token].present? &&
            (ch.options[:mode] == 'polling' || !public_https_url?(ch.options[:callback_url]))
        end

        return false if polling_channels.empty?

        poll_timeout = polling_channels.size == 1 ? 8 : 2

        polling_channels.each do |channel|
          token = channel.options[:api_token]
          offset_key = "tg_poll_offset:#{channel.id}"
          offset = Rails.cache.read(offset_key).to_i

          updates = []
          begin
            Telegram::Bot::Client.run(token) do |bot|
              response = bot.api.getUpdates(
                offset:          offset > 0 ? offset : nil,
                timeout:         poll_timeout,
                allowed_updates: %w[message edited_message callback_query channel_post edited_channel_post]
              )
              updates = if response.is_a?(Hash)
                          Array(response['result'] || response[:result])
                        elsif response.is_a?(Array)
                          response
                        else
                          []
                        end
            end
          rescue => e
            Rails.logger.warn("[TelegramLocalPolling] getUpdates error for channel ##{channel.id}: #{e.message}")
            next
          end

          updates.each do |upd|
            uid = if upd.respond_to?(:update_id)
                    upd.update_id.to_i
                  elsif upd.is_a?(Hash)
                    (upd['update_id'] || upd[:update_id]).to_i
                  else
                    0
                  end

            if uid > 0
              offset = uid + 1
              Rails.cache.write(offset_key, offset, expires_in: 30.days)
            end

            dispatch_update(upd, channel)
          end
        end

        true
      end

      def self.scheduler_process?
        $PROGRAM_NAME.to_s.include?('background-worker') ||
          ARGV.any? { |arg| arg.to_s.include?('background-worker') }
      end

      def self.start_poller_if_scheduler!
        return if @poller_started
        return unless scheduler_process?

        @poller_started = true
        Thread.new do
          sleep 5
          Rails.logger.info('[TelegramLocalPolling] Background long-polling worker started.')
          loop do
            begin
              has_channels = false
              Rails.application.executor.wrap do
                has_channels = poll_once
              end
              sleep(has_channels ? 0.5 : 4)
            rescue => e
              Rails.logger.error("[TelegramLocalPolling] worker loop error: #{e.class}: #{e.message}")
              sleep 5
            end
          end
        end
      end
    end
  end

  TelegramLocalPolling.start_poller_if_scheduler!

  # Allow admins to delete unused groups even if agents still have groups_users access to them
  if defined?(GroupsController)
    unless defined?(BriskGroupDestroyFix)
      module BriskGroupDestroyFix
        def destroy
          group = Group.find_by(id: params[:id])
          if group && current_user&.permissions?('admin.group')
            ticket_count = Ticket.where(group_id: group.id).count
            if ticket_count > 0
              render json: { error: "Cannot delete group '#{group.name}' because #{ticket_count} ticket(s) still belong to it. Move or delete those tickets first." },
                     status: :unprocessable_entity
              return
            end

            # Release safe permission/hierarchy references before delegating to Zammad's destroy
            if ActiveRecord::Base.connection.table_exists?('groups_users')
              ActiveRecord::Base.connection.execute(
                ActiveRecord::Base.sanitize_sql_array(['DELETE FROM groups_users WHERE group_id = ?', group.id])
              )
            end
            if ActiveRecord::Base.connection.table_exists?('roles_groups')
              ActiveRecord::Base.connection.execute(
                ActiveRecord::Base.sanitize_sql_array(['DELETE FROM roles_groups WHERE group_id = ?', group.id])
              )
            end
            Group.where(parent_id: group.id).update_all(parent_id: nil)
          end

          super
        end
      end
    end

    GroupsController.prepend(BriskGroupDestroyFix) unless GroupsController.ancestors.include?(BriskGroupDestroyFix)
  end

  # Ensure custom role permissions exist (Zammad 7.2 uses `label` & `description`, not `note`)
  begin
    if defined?(Permission) && ActiveRecord::Base.connection.table_exists?('permissions')
      [
        ['users_overview', 'Pengguna Aktif', 'Lihat halaman Pengguna aktif, status online/offline, dan tiket berjalan.'],
        ['agent_reviews', 'Lihat Review Agen', 'Izinkan melihat rating dan ulasan agent pada profil dan hover card.']
      ].each do |perm_name, perm_label, perm_desc|
        perm = Permission.find_or_initialize_by(name: perm_name)
        perm.label = perm_label if perm.label.blank?
        perm.description = perm_desc if perm.description.blank?
        perm.preferences = { title: perm_label } if perm.preferences.blank?
        perm.active = true if perm.active.nil?
        perm.save! if perm.new_record? || perm.changed?
      end
    end
  rescue => e
    Rails.logger.warn("[brisk_hooks] Failed to ensure custom permissions: #{e.message}")
  end
end
