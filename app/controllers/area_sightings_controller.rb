# 世話人用：自分の担当地区に届いた報告を確認し、猫の紐づけと対応状況を更新する（ストーリー3）
# 住民用の「自分の報告一覧」（SightingsController#index）とは見る人も操作も違うので、コントローラを分けている
class AreaSightingsController < ApplicationController
  # ログイン必須は ApplicationController の Authentication で自動的にかかる
  include CaretakerOnly
  caretaker_only "地区の報告一覧"

  def index
    @area = Current.user.area
    # 猫の名前と報告の写真を出すので、N+1 にならないようまとめて取得する
    @sightings = @area.sightings.includes(:cat).with_attached_photo.order(created_at: :desc, id: :desc)
    # 紐づけの選択肢は、担当地区の猫だけ
    @cats = @area.cats.order(:id)
  end

  def update
    # 自分の地区の報告の中から探すので、他の地区の報告の ID を指定されると 404 になる
    sighting = Current.user.area.sightings.find(params[:id])
    sighting.assign_attributes(sighting_params)
    # 猫の紐づけも世話人の対応の1つなので、未確認のまま猫を紐づけたら「確認済」にする
    # （確認済になると報告者は編集できなくなるので、住民が猫や地区を変えて一覧から消えることがない #49）
    if sighting.will_save_change_to_cat_id? && sighting.cat_id.present? && sighting.status == "未確認"
      sighting.status = "確認済"
    end

    if sighting.save
      redirect_to area_sightings_path, notice: "報告を更新しました"
    else
      redirect_to area_sightings_path, alert: "更新できませんでした：#{sighting.errors.map(&:message).join('、')}"
    end
  end

  private

  # 世話人が変えてよいのは「どの猫か」と「対応状況」だけ（報告の内容や地区は変えさせない）
  def sighting_params
    params.require(:sighting).permit(:cat_id, :status)
  end
end
