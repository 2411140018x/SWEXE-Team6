# 世話人用：自分の担当地区に届いた報告を確認し、猫の紐づけと対応状況を更新する（ストーリー3）
# 住民用の「自分の報告一覧」（SightingsController#index）とは見る人も操作も違うので、コントローラを分けている
class AreaSightingsController < ApplicationController
  # ログイン必須は ApplicationController の Authentication で自動的にかかる
  before_action :require_caretaker

  def index
    @area = Current.user.area
    # 猫の名前を出すので、N+1 にならないようまとめて取得する
    @sightings = @area.sightings.includes(:cat).order(created_at: :desc, id: :desc)
    # 紐づけの選択肢は、担当地区の猫だけ
    @cats = @area.cats.order(:id)
  end

  def update
    # 自分の地区の報告の中から探すので、他の地区の報告の ID を指定されると 404 になる
    sighting = Current.user.area.sightings.find(params[:id])

    if sighting.update(sighting_params)
      redirect_to area_sightings_path, notice: "報告を更新しました"
    else
      redirect_to area_sightings_path, alert: "更新できませんでした：#{sighting.errors.map(&:message).join('、')}"
    end
  end

  private

  def require_caretaker
    unless Current.user.caretaker?
      redirect_to root_path, alert: "地区の報告一覧は、世話人のアカウントで利用できます"
      return
    end

    # 世話人なのに担当地区が入っていない（マイグレーション直後の既存アカウントなど）ときは、
    # 「世話人ではない」と誤解されないよう、原因が分かるメッセージにする
    return if Current.user.area.present?

    redirect_to root_path, alert: "担当地区が登録されていません。市の担当者に地区の登録を依頼してください"
  end

  # 世話人が変えてよいのは「どの猫か」と「対応状況」だけ（報告の内容や地区は変えさせない）
  def sighting_params
    params.require(:sighting).permit(:cat_id, :status)
  end
end
