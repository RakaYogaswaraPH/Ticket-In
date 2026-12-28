# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

Zammad::Application.routes.draw do
  api_path = Rails.configuration.api_path

  match api_path + '/ai_chat/config',         to: 'ai_chat#widget_config',  via: :get
  match api_path + '/ai_chat/admin/config',   to: 'ai_chat#admin_show',     via: :get
  match api_path + '/ai_chat/admin/config',   to: 'ai_chat#admin_update',   via: :put
  match api_path + '/ai_chat/admin/test',     to: 'ai_chat#admin_test',     via: :post
  match api_path + '/ai_chat/confirm_action', to: 'ai_chat#confirm_action', via: :post
  match api_path + '/ai_chat/cancel_action',  to: 'ai_chat#cancel_action',  via: :post
  match api_path + '/ai_chat',                to: 'ai_chat#chat',           via: :post
end
