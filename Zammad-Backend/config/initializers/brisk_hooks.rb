# Inject custom concerns, associations, and session guards into core Zammad models
# at runtime without overriding upstream app/models/ticket.rb or app/models/user.rb.
Rails.application.config.to_prepare do
  if defined?(Ticket) && defined?(Ticket::SetsCloseTime)
    Ticket.include(Ticket::SetsCloseTime) unless Ticket.included_modules.include?(Ticket::SetsCloseTime)
    Ticket.include(Ticket::TriggersRating) unless Ticket.included_modules.include?(Ticket::TriggersRating)
    Ticket.has_many(:ratings, class_name: 'TicketRating', dependent: :destroy) unless Ticket.reflect_on_association(:ratings)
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
    rescue ActiveRecord::NoDatabaseError, ActiveRecord::StatementInvalid => e
      Rails.logger.warn("[BriskBranding] Deferred setting registration: #{e.message}")
    end
  end
end
