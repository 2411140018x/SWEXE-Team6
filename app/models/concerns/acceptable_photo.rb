# 写真（has_one_attached :photo）として受け付けるファイルのチェック
# 猫の写真（Issue #43）と報告の写真（Issue #52）で同じ決まりを使うため、ここにまとめる
#
# 使い方（モデルで）：
#   has_one_attached :photo
#   include AcceptablePhoto
#
# 定数はモデルからも参照できる（例：Cat::PHOTO_CONTENT_TYPES を登録フォームの accept に使う）
module AcceptablePhoto
  extend ActiveSupport::Concern

  # 受け付けるファイルの種類と大きさ
  PHOTO_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  PHOTO_MAX_SIZE = 5.megabytes

  included do
    validate :photo_must_be_acceptable_image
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
