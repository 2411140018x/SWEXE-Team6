# 世話人用：猫ごとの世話の記録（給餌・不妊手術・通院）を追加する（ストーリー2）
# 記録の一覧と追加フォームは猫の詳細画面（CatsController#show）に表示している
class CareLogsController < ApplicationController
  # ログイン必須は ApplicationController の Authentication で自動的にかかる
  before_action :require_caretaker

  def create
    # 担当地区の猫の中から探すので、他の地区の猫の ID を指定されると 404 になる
    @cat = Current.user.area.cats.find(params[:cat_id])
    @care_log = @cat.care_logs.new(care_log_params)
    @care_log.user = Current.user

    if @care_log.save
      # 再読み込みで二重登録されないよう、保存後は redirect で詳細画面へ戻る
      redirect_to cat_path(@cat), notice: "世話の記録を追加しました"
    else
      # 入力内容とエラーを残したまま、詳細画面をもう一度表示する
      @sightings = @cat.sightings.order(created_at: :desc, id: :desc)
      # order を付けるとデータベースから読み直すので、保存に失敗した記録は一覧に混ざらない
      @care_logs = @cat.care_logs.order(done_on: :desc, id: :desc)
      render "cats/show", status: :unprocessable_entity
    end
  end

  private

  # CatsController / AreaSightingsController の require_caretaker と同じ形にそろえている
  def require_caretaker
    unless Current.user.caretaker?
      redirect_to root_path, alert: "世話の記録は、世話人のアカウントで利用できます"
      return
    end

    return if Current.user.area.present?

    redirect_to root_path, alert: "担当地区が登録されていません。市の担当者に地区の登録を依頼してください"
  end

  # 世話人が入力するのは記録の中身だけ。猫（cat_id）や記録者（user_id）は送られてきても使わない
  def care_log_params
    params.require(:care_log).permit(:kind, :done_on, :note)
  end
end
