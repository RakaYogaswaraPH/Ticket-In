# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

Zammad::Application.routes.draw do
  api_path = Rails.configuration.api_path

  match api_path + '/profile',                  to: 'custom_profile#update',          via: :put
  match api_path + '/user_hover_card/:id',      to: 'custom_profile#hover_card',      via: :get
  match api_path + '/ticket_users/:ticket_id',  to: 'custom_profile#ticket_users',    via: :get
  match api_path + '/admin/users/:id',          to: 'custom_profile#destroy_user',    via: :delete
  match api_path + '/branding',                 to: 'custom_profile#show_branding',   via: :get
  match api_path + '/branding',                 to: 'custom_profile#update_branding', via: :put
  match api_path + '/branding/reset',           to: 'custom_profile#reset_branding',  via: :post
end
