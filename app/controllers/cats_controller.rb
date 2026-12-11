class CatsController < ApplicationController
  # 猫台帳を見るだけならログイン不要（閲覧する人向け）
  allow_unauthenticated_access only: :index
  # 猫を登録できるのは、担当地区のある世話人だけ（ストーリー1）
  before_action :require_caretaker, only: [ :new, :create ]

  def index
    # カードに地区名を表示するので、N+1にならないよう地区もまとめて取得する
    @cats = Cat.includes(:area).order(:id)
  end

  def show
    # 存在しないIDのときは find が ActiveRecord::RecordNotFound を出し、Railsが404にする
    @cat = Cat.find(params[:id])
    # 報告は新しい順。同じ時刻の報告があっても順番がぶれないよう id でも並べる（自分の報告一覧と同じ）
    @sightings = @cat.sightings.order(created_at: :desc, id: :desc)
    # 世話の記録は実施日の新しい順。同じ日の記録は後から追加したものを上にする
    @care_logs = @cat.care_logs.order(done_on: :desc, id: :desc)
    # 追加フォームの初期値。実施日は今日（日本時間）にしておく
    @care_log = CareLog.new(done_on: CareLog.today)
  end

  def new
    @cat = Cat.new
  end

  def create
    # 登録した世話人は Current.user.cats で自動的に入る
    @cat = Current.user.cats.new(cat_params)
    # 地区は入力させず、世話人の担当地区にする（他の地区の猫を登録できないように）
    @cat.area = Current.user.area

    if @cat.save
      # 再読み込みで二重登録されないよう、保存後は redirect で詳細画面へ移動する
      redirect_to cat_path(@cat), notice: "猫を登録しました"
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  # AreaSightingsController#require_caretaker と同じ形にそろえている
  def require_caretaker
    unless Current.user.caretaker?
      redirect_to root_path, alert: "猫の登録は、世話人のアカウントで利用できます"
      return
    end

    return if Current.user.area.present?

    redirect_to root_path, alert: "担当地区が登録されていません。市の担当者に地区の登録を依頼してください"
  end

  # 世話人が入力するのは猫の情報だけ。地区（area_id）や登録者（user_id）は送られてきても使わない
  def cat_params
    params.require(:cat).permit(:name, :features, :sex, :ear_cut)
  end
end
