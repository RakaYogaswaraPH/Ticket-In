# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class Controllers::PermissionsControllerPolicy < Controllers::ApplicationControllerPolicy
  def index?
    user.permissions?('admin.role') || user.permissions?('admin')
  end
end
