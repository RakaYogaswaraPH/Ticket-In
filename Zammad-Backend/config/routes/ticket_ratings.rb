# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

Zammad::Application.routes.draw do
  api_path = Rails.configuration.api_path

  match api_path + '/ticket_ratings/:ticket_id', to: 'ticket_ratings#show', via: :get
  match api_path + '/ticket_ratings',            to: 'ticket_ratings#create', via: :post
  match api_path + '/agent_rating/:user_id',     to: 'ticket_ratings#agent_summary', via: :get
end
