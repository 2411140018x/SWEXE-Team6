class CatsController < ApplicationController
  # 猫台帳を見るだけならログイン不要（閲覧する人向け）
  allow_unauthenticated_access only: :index
  # 猫を登録できるのは、担当地区のある世話人だけ（ストーリー1）
  include CaretakerOnly
  caretaker_only "猫の登録", only: [ :new, :create ]

  def index
    # カードに地区名と写真を表示するので、N+1にならないよう地区と写真もまとめて取得する
    @cats = Cat.includes(:area).with_attached_photo.order(:id)
  end

  def show
    # 存在しないIDのときは find が ActiveRecord::RecordNotFound を出し、Railsが404にする
    @cat = Cat.find(params[:id])
    # 報告は新しい順。同じ時刻の報告があっても順番がぶれないよう id でも並べる（自分の報告一覧と同じ）
    # 報告の写真も出すので、N+1 にならないようまとめて取得する（Issue #51）
    @sightings = @cat.sightings.with_attached_photo.order(created_at: :desc, id: :desc)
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

  # 世話人が入力するのは猫の情報と写真だけ。地区（area_id）や登録者（user_id）は送られてきても使わない
  def cat_params
    params.require(:cat).permit(:name, :features, :sex, :ear_cut, :photo)
  end
end
