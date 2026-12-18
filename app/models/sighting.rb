class Sighting < ApplicationRecord
  KINDS = %w[目撃 ふん尿 庭荒らし 鳴き声 その他].freeze
  STATUSES = %w[未確認 確認済 対応済].freeze

  belongs_to :user
  # 地区は下の validates で日本語メッセージ付きで必須チェックする
  belongs_to :area, optional: true
  # 住民はどの猫か分からないことが多いので空でもよい（後で世話人が紐づける）
  belongs_to :cat, optional: true
  # 報告に添える写真（1件につき1枚、任意）。README のデータモデルどおり（ストーリー4・Issue #51）
  has_one_attached :photo
  # 写真の種類（JPEG・PNG・WebP）と大きさ（5MBまで）のチェック。猫の写真と同じ決まり（app/models/concerns/acceptable_photo.rb）
  include AcceptablePhoto

  validates :area, presence: { message: "地区を選んでください（猫を選んだ場合は自動で入ります）" }
  validates :kind, inclusion: { in: KINDS, message: "報告の種類を選んでください" }
  validates :description, presence: { message: "報告内容を記入してください" }
  validates :status, inclusion: { in: STATUSES, message: "対応状況を選んでください" }
  # 存在しない猫の ID が送られると cat が nil になり、下の地区チェックも素通りして
  # 保存時に外部キー制約で 500 になるので、ID が入っているときは猫が実在するか確かめる
  validates :cat, presence: { message: "選んだ猫が見つかりません" }, if: :cat_id?
  validate :cat_must_be_in_same_area

  # 報告した人が内容を直せるのは、世話人がまだ確認していない（未確認の）報告だけ
  # 確認したあとに内容が変わると、世話人の対応と話が食い違ってしまうため
  def editable?
    status == "未確認"
  end

  private

  # 報告と猫の地区がずれるとデータの整合性が崩れる（地区ごとの集計もずれる）ので、
  # 猫を紐づけるときは、報告と同じ地区の猫だけにする
  def cat_must_be_in_same_area
    return if cat.nil? || area.nil?
    return if cat.area_id == area_id

    errors.add(:cat, "猫は、報告と同じ地区の猫を選んでください")
  end
end
