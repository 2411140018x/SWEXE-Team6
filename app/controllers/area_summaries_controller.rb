class AreaSummariesController < ApplicationController
  # 被害として数える報告の種類。「目撃」は猫を見かけただけで被害ではないので数えない
  DAMAGE_KINDS = (Sighting::KINDS - [ "目撃" ]).freeze

  # 表の1行分（1地区、または合計）
  Row = Struct.new(:name, :cat_count, :ear_cut_count, :damage_count, keyword_init: true) do
    # 耳先カット率（%、小数点以下1桁）。猫が0匹のときは 0 で割らないよう nil を返す
    def ear_cut_rate
      return nil if cat_count.zero?

      (ear_cut_count * 100.0 / cat_count).round(1)
    end
  end

  # ログイン必須は ApplicationController の Authentication で自動的にかかる
  # そのうえで、地区ごとの集計は市の職員だけが見られる（SightingsController#require_reporter と同じ形）
  before_action :require_city_staff

  def index
    # 集計用のテーブルは作らず、Cat と Sighting を地区ごとに数える（README 4章）
    # 地区の数が増えてもSQLの回数が変わらないよう、group(:area_id).count で地区ごとの件数をまとめて取る
    cat_counts     = Cat.group(:area_id).count
    ear_cut_counts = Cat.where(ear_cut: true).group(:area_id).count
    damage_counts  = Sighting.where(kind: DAMAGE_KINDS).group(:area_id).count

    # 猫も報告も無い地区も表に出すため、地区の一覧を基準にする（件数が無い地区は 0）
    @rows = Area.order(:id).map do |area|
      Row.new(
        name: area.name,
        cat_count: cat_counts.fetch(area.id, 0),
        ear_cut_count: ear_cut_counts.fetch(area.id, 0),
        damage_count: damage_counts.fetch(area.id, 0)
      )
    end

    @total = Row.new(
      name: "合計",
      cat_count: @rows.sum(&:cat_count),
      ear_cut_count: @rows.sum(&:ear_cut_count),
      damage_count: @rows.sum(&:damage_count)
    )
  end

  private

  def require_city_staff
    return if Current.user.city_staff?

    redirect_to root_path, alert: "市の職員のみ閲覧できます"
  end
end
