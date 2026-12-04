class AreaSummariesController < ApplicationController
  # ログイン必須は ApplicationController の Authentication で自動的にかかる
  # そのうえで、地区ごとの集計は市の職員だけが見られる（SightingsController#require_reporter と同じ形）
  before_action :require_city_staff

  def index
  end

  private

  def require_city_staff
    return if Current.user.city_staff?

    redirect_to root_path, alert: "市の職員のみ閲覧できます"
  end
end
