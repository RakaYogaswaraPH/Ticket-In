# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class ActivityStreamController < ApplicationController
  prepend_before_action :authentication_check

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
end
