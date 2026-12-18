class Cat < ApplicationRecord
  SEXES = %w[オス メス 不明].freeze

  belongs_to :area
  # 登録した世話人。seeds で入れた猫は登録者が分からないので空でもよい
  belongs_to :user, optional: true
  has_many :sightings, dependent: :nullify
  # 世話の記録はその猫についてのものなので、猫を消したら一緒に消す
  has_many :care_logs, dependent: :destroy
  # 猫の写真（1匹につき1枚、任意）。README のデータモデルどおり
  has_one_attached :photo
  # 写真の種類（JPEG・PNG・WebP）と大きさ（5MBまで）のチェック。報告の写真と同じ決まり（app/models/concerns/acceptable_photo.rb）
  include AcceptablePhoto

  validates :name, presence: { message: "呼び名を入力してください" }
  validates :sex, inclusion: { in: SEXES, message: "性別を選んでください" }

  # 世話の記録を追加できるのは、この猫がいる地区を担当している世話人だけ
  def care_loggable_by?(user)
    user.present? && user.caretaker? && user.area_id.present? && user.area_id == area_id
  end
end
