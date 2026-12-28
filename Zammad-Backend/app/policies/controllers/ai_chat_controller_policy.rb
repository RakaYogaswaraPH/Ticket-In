# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class Controllers::AIChatControllerPolicy < Controllers::ApplicationControllerPolicy
  default_permit!(['ticket.agent', 'ticket.customer', 'admin'])
end
