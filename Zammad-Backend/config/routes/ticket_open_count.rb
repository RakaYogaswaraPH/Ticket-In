# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

Zammad::Application.routes.draw do
  api_path = Rails.configuration.api_path

  match api_path + '/ticket_open_count', to: 'ticket_open_count#index', via: :get
  match api_path + '/ticket_open_count/clear_activity', to: 'ticket_open_count#clear_activity', via: %i[post delete]
  match api_path + '/activity_stream/clear', to: 'activity_stream#clear', via: %i[post delete]
end

