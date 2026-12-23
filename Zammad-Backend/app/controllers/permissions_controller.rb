# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class PermissionsController < ApplicationController
  prepend_before_action :authenticate_and_authorize!

  # GET /api/v1/permissions
  def index
    render json: Permission.where(active: true).order(:id), status: :ok
  end
end
