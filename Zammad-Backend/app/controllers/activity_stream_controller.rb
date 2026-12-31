# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class ActivityStreamController < ApplicationController
  prepend_before_action :authentication_check
  before_action :authorize_admin!, only: %i[clear]

  # GET /api/v1/activity_stream
  def show
    activity_stream = current_user.activity_stream(params[:limit])

    if response_expand?
      list = activity_stream.map(&:attributes_with_association_names)
      render json: list, status: :ok
      return
    end

    if response_full?
      assets = {}
      item_ids = []
      activity_stream.each do |item|
        item_ids.push item.id
        assets = item.assets(assets)
      end
      render json: {
        record_ids: item_ids,
        assets:     assets,
      }, status: :ok
      return
    end

    all = activity_stream.map(&:attributes_with_association_ids)
    render json: all, status: :ok
  end

  # POST /api/v1/activity_stream/clear or DELETE /api/v1/activity_stream
  def clear
    unless current_user&.permissions?('admin') || current_user&.roles&.exists?(name: 'Admin')
      return render json: {
        result:  'error',
        success: false,
        error:   'Akses ditolak. Hanya Administrator yang dapat menghapus log aktivitas.'
      }, status: :forbidden
    end

    count = ActivityStream.count
    ActivityStream.delete_all

    render json: {
      result:        'ok',
      success:       true,
      deleted_count: count,
      message:       "Berhasil menghapus #{count} log aktivitas."
    }, status: :ok
  rescue => e
    logger.error "Clear ActivityStream error: #{e.class}: #{e.message}"
    render json: { result: 'error', success: false, error: 'Gagal menghapus log aktivitas.' }, status: :internal_server_error
  end

  private

  def authorize_admin!
    return if current_user&.permissions?('admin') || current_user&.roles&.exists?(name: 'Admin')

    render json: {
      result:  'error',
      success: false,
      error:   'Akses ditolak. Hanya Administrator yang dapat menghapus log aktivitas.'
    }, status: :forbidden
  end
end
