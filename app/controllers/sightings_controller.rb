class SightingsController < ApplicationController
  # ログイン必須は ApplicationController の Authentication で自動的にかかる
  # そのうえで、報告の機能は住民・世話人だけが使える（市の職員は使えない）
  before_action :require_reporter
  # 編集できるのは、自分の報告で、まだ世話人が確認していない（未確認の）ものだけ
  before_action :set_editable_sighting, only: [ :edit, :update ]

  def index
    # 自分の報告だけを新しい順に表示する。猫と地区の名前、報告の写真を出すので N+1 にならないようまとめて取得する
    @sightings = Current.user.sightings.includes(:cat, :area).with_attached_photo.order(created_at: :desc, id: :desc)
  end

  def new
    @sighting = Sighting.new
  end

  def create
    @sighting = Current.user.sightings.new(sighting_params)
    # 猫を選んだ場合は、地区はその猫の地区にそろえる
    @sighting.area = @sighting.cat.area if @sighting.cat

    if @sighting.save
      # 完了画面は redirect で出す（再読み込みで二重登録されないように）
      redirect_to complete_sightings_path
    else
      render :new, status: :unprocessable_entity
    end
  end

  def complete
  end

  def edit
  end

  def update
    attributes = sighting_params
    # 「写真を外す」にチェックがあっても、新しい写真を選んだときは差し替えだけにする（新しい写真まで消さないため）
    remove_photo = params.dig(:sighting, :remove_photo) == "1" && attributes[:photo].blank?

    @sighting.assign_attributes(attributes)
    # 新規報告と同じく、猫を選んだ場合は地区をその猫の地区にそろえる
    @sighting.area = @sighting.cat.area if @sighting.cat

    if @sighting.save
      # 写真を外すのは、ほかの入力が正しく保存できたときだけ。保存先のファイルも消す
      @sighting.photo.purge if remove_photo && @sighting.photo.attached?
      redirect_to sightings_path, notice: "報告を更新しました"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def require_reporter
    return if Current.user.can_report?

    redirect_to root_path, alert: "猫の報告は、住民・世話人のアカウントで利用できます"
  end

  def set_editable_sighting
    # 自分の報告の中から探すので、他の人の報告の ID を指定されると 404 になる
    @sighting = Current.user.sightings.find(params[:id])
    # 保存済みの写真。新しい写真を選んで入力エラーになったときも、こちらを「今の写真」として出す
    @current_photo = @sighting.photo.attachment if @sighting.photo.attached?
    return if @sighting.editable?

    redirect_to sightings_path, alert: "世話人が確認した報告は編集できません"
  end

  # 報告者が入力できるのは報告の中身と写真だけ。対応状況（status）は世話人が変えるので受け付けない
  def sighting_params
    permitted = params.require(:sighting).permit(:cat_id, :area_id, :kind, :description, :photo)
    # 写真を選ばずに送ると空の値になることがあり、そのまま入れると保存済みの写真が外れてしまうので取り除く
    permitted.delete(:photo) if permitted[:photo].blank?
    permitted
  end
end
