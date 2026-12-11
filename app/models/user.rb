class User < ApplicationRecord
  ROLES = %w[世話人 住民 市の職員].freeze
  # 猫の報告ができるのは地域に住んでいる人（住民・世話人）
  REPORTER_ROLES = %w[世話人 住民].freeze

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :sightings
  # 世話人が登録した猫。アカウントを消しても猫の台帳は残す（登録者だけ空にする）
  has_many :cats, dependent: :nullify
  # 世話人が残した世話の記録。アカウントを消しても記録は残す（記録者だけ空にする）
  has_many :care_logs, dependent: :nullify
  # 担当・居住地区。市の職員は地区を持たないので空でもよい
  belongs_to :area, optional: true

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :role, inclusion: { in: ROLES }
  # 世話人は自分の地区の報告に対応するので、地区が必須
  validates :area, presence: { message: "世話人は担当地区を選んでください" }, if: :caretaker?

  def caretaker?
    role == "世話人"
  end

  def city_staff?
    role == "市の職員"
  end

  def can_report?
    REPORTER_ROLES.include?(role)
  end
end
