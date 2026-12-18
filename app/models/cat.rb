class Cat < ApplicationRecord
  SEXES = %w[オス メス 不明].freeze
  # 写真として受け付けるファイルの種類と大きさ（Issue #43）
  PHOTO_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  PHOTO_MAX_SIZE = 5.megabytes
  # 猫台帳一覧の「耳先カット」の絞り込みで使う値（画面の表示 => URLに入る値。Issue #48）
  EAR_CUT_FILTERS = { "あり" => "yes", "なし" => "no" }.freeze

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

  # ===== 猫台帳一覧の検索・絞り込み（Issue #48） =====
  # どの条件も、空や決まっていない値のときは絞り込まない（URLを書き換えられても500にしないため）

  # 呼び名か特徴に、キーワードを含む猫
  # % や _ は「何でも」「どれか1文字」の意味にならないよう、文字としてエスケープする
  # （SQLite の LIKE にはエスケープ文字の決まりが無いので、ESCAPE で「\」を指定する）
  scope :keyword_search, ->(keyword) {
    # 前後の空白を消す。strip は全角スペース（日本語入力でよく入る）を消さないので、[[:space:]] で消す
    keyword = keyword.to_s.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "")
    next all if keyword.empty?

    pattern = "%#{sanitize_sql_like(keyword)}%"
    where("cats.name LIKE :pattern ESCAPE '\\' OR cats.features LIKE :pattern ESCAPE '\\'", pattern: pattern)
  }

  # 地区で絞り込む。数字でない値は無視する（存在しない地区のIDなら0匹になる）
  scope :in_area, ->(area_id) {
    next all unless area_id.to_s.match?(/\A\d+\z/)

    where(area_id: area_id.to_i)
  }

  # 耳先カットの有無で絞り込む（"yes" / "no" 以外は無視する）
  scope :with_ear_cut, ->(value) {
    case value
    when EAR_CUT_FILTERS["あり"] then where(ear_cut: true)
    when EAR_CUT_FILTERS["なし"] then where(ear_cut: false)
    else all
    end
  }

  # 性別で絞り込む（オス／メス／不明 以外は無視する）
  scope :with_sex, ->(sex) {
    next all unless SEXES.include?(sex)

    where(sex: sex)
  }

  # 4つの条件をまとめて使う。条件はすべて満たす猫だけ（AND）
  def self.search(keyword: nil, area_id: nil, ear_cut: nil, sex: nil)
    keyword_search(keyword).in_area(area_id).with_ear_cut(ear_cut).with_sex(sex)
  end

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
