# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class TicketOpenCountController < ApplicationController
  prepend_before_action :authentication_check

  # GET /api/v1/ticket_open_count
  # Returns real-time live metrics directly from database:
  # 1. Total tickets count (live)
  # 2. Open tickets count (live)
  # 3. Currently logged-in agent rating & total reviews (live per agent)
  # 4. Fastest & slowest SLA duration from closed tickets
  def index
    # 1. Open tickets count (dynamic: any ticket in open state category)
    open_state_ids = Ticket::State.by_category_ids(:open)
    open_count = Ticket.where(state_id: open_state_ids).count

    # 2. Total tickets in the system
    total_count = Ticket.count

    # 3. Agent reviews & rating for currently logged in agent
    agent_id = current_user ? current_user.id : nil
    if agent_id && defined?(TicketRating)
      agent_ratings = TicketRating.where(agent_id: agent_id)
      agent_reviews_count = agent_ratings.count
      agent_avg_rating = agent_reviews_count.positive? ? agent_ratings.average(:rating).to_f.round(1) : 0.0
    else
      agent_reviews_count = 0
      agent_avg_rating = 0.0
    end

    # 4. SLA Durations (Fastest & Slowest from closed tickets)
    closed_scope = Ticket.joins(:state).where(ticket_states: { name: 'closed' }).where.not(close_in_min: nil)
    raw_durations = closed_scope.pick(
      Arel.sql('MIN(tickets.close_in_min)'),
      Arel.sql('MAX(tickets.close_in_min)')
    )

    min_min = raw_durations && raw_durations[0] ? raw_durations[0].to_i : nil
    max_min = raw_durations && raw_durations[1] ? raw_durations[1].to_i : nil

    render json: {
      open_count: open_count,
      total_count: total_count,
      agent_rating: agent_avg_rating,
      agent_total_reviews: agent_reviews_count,
      agent_name: current_user&.fullname,
      min_duration_min: min_min,
      max_duration_min: max_min,
      min_duration_human: format_duration(min_min),
      max_duration_human: format_duration(max_min)
    }, status: :ok
  end

  # POST/DELETE /api/v1/ticket_open_count/clear_activity
  def clear_activity
    count = ActivityStream.count
    ActivityStream.delete_all

    render json: {
      result:        'ok',
      success:       true,
      deleted_count: count,
      message:       "Berhasil menghapus #{count} log aktivitas."
    }, status: :ok
  rescue => e
    logger.error "Clear ActivityStream error: #{e.message}"
    render json: { result: 'error', success: false, error: e.message }, status: :internal_server_error
  end

  private

  def format_duration(minutes)
    return '-' if minutes.blank? || minutes.to_f < 0
    return '< 1 mnt' if minutes.to_f.zero?

    mins = minutes.to_f.round
    days = mins / 1440
    hours = (mins % 1440) / 60
    rem_mins = mins % 60

    parts = []
    parts << "#{days} hari" if days > 0
    parts << "#{hours} jam" if hours > 0
    parts << "#{rem_mins} mnt" if rem_mins > 0 || parts.empty?
    parts.join(' ')
  end
end
