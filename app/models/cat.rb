class Cat < ApplicationRecord
  SEXES = %w[オス メス 不明].freeze
  # 写真として受け付けるファイルの種類と大きさ（Issue #43）
  PHOTO_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  PHOTO_MAX_SIZE = 5.megabytes

  belongs_to :area
  # 登録した世話人。seeds で入れた猫は登録者が分からないので空でもよい
  belongs_to :user, optional: true
  has_many :sightings, dependent: :nullify
  # 世話の記録はその猫についてのものなので、猫を消したら一緒に消す
  has_many :care_logs, dependent: :destroy
  # 猫の写真（1匹につき1枚、任意）。README のデータモデルどおり
  has_one_attached :photo

  validates :name, presence: { message: "呼び名を入力してください" }
  validates :sex, inclusion: { in: SEXES, message: "性別を選んでください" }
  validate :photo_must_be_acceptable_image

  # 世話の記録を追加できるのは、この猫がいる地区を担当している世話人だけ
  def care_loggable_by?(user)
    user.present? && user.caretaker? && user.area_id.present? && user.area_id == area_id
  end

  private

  # 写真は任意。付けた場合だけ、種類と大きさを確かめる
  # content_type は Active Storage がファイル先頭の目印（マジックナンバー）で判定するので、
  # PDF などを .jpg に名前だけ変えたファイルははじける（目印の無いただの文字のファイルは、拡張子で判定される）
  def photo_must_be_acceptable_image
    return unless photo.attached?

    unless PHOTO_CONTENT_TYPES.include?(photo.blob.content_type)
      errors.add(:photo, "写真はJPEG・PNG・WebPの画像を選んでください")
    end

    if photo.blob.byte_size > PHOTO_MAX_SIZE
      errors.add(:photo, "写真は5MB以下のファイルを選んでください")
    end
  end
end
