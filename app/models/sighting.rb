class Sighting < ApplicationRecord
  KINDS = %w[目撃 ふん尿 庭荒らし 鳴き声 その他].freeze
  STATUSES = %w[未確認 確認済 対応済].freeze

  belongs_to :user
  # 地区は下の validates で日本語メッセージ付きで必須チェックする
  belongs_to :area, optional: true
  # 住民はどの猫か分からないことが多いので空でもよい（後で世話人が紐づける）
  belongs_to :cat, optional: true

  validates :area, presence: { message: "地区を選んでください（猫を選んだ場合は自動で入ります）" }
  validates :kind, inclusion: { in: KINDS, message: "報告の種類を選んでください" }
  validates :description, presence: { message: "報告内容を記入してください" }
  validates :status, inclusion: { in: STATUSES, message: "対応状況を選んでください" }
  validate :cat_must_be_in_same_area

  private

  # 報告と猫の地区がずれるとデータの整合性が崩れる（地区ごとの集計もずれる）ので、
  # 猫を紐づけるときは、報告と同じ地区の猫だけにする
  def cat_must_be_in_same_area
    return if cat.nil? || area.nil?
    return if cat.area_id == area_id

    errors.add(:cat, "猫は、報告と同じ地区の猫を選んでください")
  end
end
