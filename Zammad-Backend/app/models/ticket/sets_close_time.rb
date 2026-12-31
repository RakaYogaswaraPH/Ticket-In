# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Adds close time (if missing) when tickets are closed, and triggers live dashboard stats sync.
module Ticket::SetsCloseTime
  extend ActiveSupport::Concern

  included do
    before_create :ticket_set_close_time
    before_update :ticket_set_close_time
    after_commit :broadcast_dashboard_stats_update, on: %i[create update destroy]
  end

  private

  def broadcast_dashboard_stats_update
    # When ticket is created, closed, or reopened by client/agent:
    # Trigger Stats.generate asynchronously (debounced with connection pooling)
    return if Rails.cache.read('brisk:stats_generate_pending')

    Rails.cache.write('brisk:stats_generate_pending', true, expires_in: 3.seconds)
    Thread.new do
      sleep 0.5
      ActiveRecord::Base.connection_pool.with_connection do
        Stats.generate rescue nil
      end
    ensure
      Rails.cache.delete('brisk:stats_generate_pending') rescue nil
    end
  end

  def ticket_set_close_time

    # return if we run import mode
    return true if Setting.get('import_mode')

    # check if ticket is closed now
    return true if !ticket_closed?(self)

    # set last close_at
    if changes_to_save['state_id'].present? || last_close_at.blank?
      self.last_close_at = Time.zone.now
    end

    # auto-assign closing staff as owner if ticket was still unassigned (owner_id == 1 / nil)
    if owner_id.blank? || owner_id == 1
      actor_id = UserInfo.current_user_id || updated_by_id
      if actor_id.present? && actor_id != 1 && actor_id != customer_id
        actor = User.lookup(id: actor_id)
        self.owner_id = actor.id if actor && actor.roles.where(name: %w[Admin Agent]).any?
      end
    end

    # check if close_at is already set
    self.close_at ||= Time.zone.now

    # calculate close duration in minutes
    if created_at.present?
      effective_close = last_close_at || close_at
      self.close_in_min = [((effective_close - created_at) / 60).round, 0].max
    end

    # calculate first response duration in minutes if present
    if first_response_at.present? && created_at.present? && first_response_in_min.blank?
      self.first_response_in_min = [((first_response_at - created_at) / 60).round, 0].max
    end
  end

  public

  def resolved_handler_user
    if owner_id.present? && owner_id != 1
      assigned = User.lookup(id: owner_id)
      return assigned if assigned && assigned.login.present? && assigned.login != '-'
    end

    # 1. Check ticket history for who moved state to 'closed'
    if defined?(History) && id.present?
      close_entry = History.list('Ticket', id).reverse.find do |h|
        h['attribute'] == 'state' && h['value_to'] == 'closed' && h['created_by_id'].present? && h['created_by_id'] != 1
      end
      if close_entry
        closer = User.lookup(id: close_entry['created_by_id'])
        return closer if closer && closer.id != customer_id && closer.login.present? && closer.login != '-'
      end
    end

    # 2. Check latest staff article reply/note on this ticket
    if id.present?
      last_staff_id = Ticket::Article.where(ticket_id: id)
                                     .where.not(created_by_id: [1, customer_id].compact)
                                     .order(id: :desc)
                                     .limit(1)
                                     .pick(:created_by_id)
      if last_staff_id
        replier = User.lookup(id: last_staff_id)
        return replier if replier && replier.login.present? && replier.login != '-'
      end
    end

    # 3. Fallback to updated_by if updated by staff (Admin/Agent)
    if updated_by_id.present? && updated_by_id != 1 && updated_by_id != customer_id
      updater = User.lookup(id: updated_by_id)
      return updater if updater && updater.roles.where(name: %w[Admin Agent]).any?
    end

    nil
  end

  private

  def ticket_closed?(ticket)
    return false if !ticket.state_id

    state = Ticket::State.lookup(id: ticket.state_id)
    state_type = Ticket::StateType.lookup(id: state.state_type_id)
    return true if state_type.name == 'closed'

    false
  end

end
