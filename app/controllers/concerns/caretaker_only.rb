# 世話人だけが使える画面のための共通処理
# 「世話人であること」と「担当地区が登録されていること」を確認し、満たさなければトップに戻す
#
# 使い方（コントローラで）：
#   include CaretakerOnly
#   caretaker_only "猫の登録", only: [ :new, :create ]
#
# 第1引数の機能名は「〇〇は、世話人のアカウントで利用できます」というメッセージに使う
module CaretakerOnly
  extend ActiveSupport::Concern

  class_methods do
    def caretaker_only(feature_name, **options)
      before_action(**options) { require_caretaker(feature_name) }
    end
  end

  private

  def require_caretaker(feature_name)
    unless Current.user.caretaker?
      redirect_to root_path, alert: "#{feature_name}は、世話人のアカウントで利用できます"
      return
    end

    # 世話人なのに担当地区が入っていない（マイグレーション直後の既存アカウントなど）ときは、
    # 「世話人ではない」と誤解されないよう、原因が分かるメッセージにする
    return if Current.user.area.present?

    redirect_to root_path, alert: "担当地区が登録されていません。市の担当者に地区の登録を依頼してください"
  end
end
