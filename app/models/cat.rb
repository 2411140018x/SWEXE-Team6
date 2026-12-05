class Cat < ApplicationRecord
  SEXES = %w[オス メス 不明].freeze

  belongs_to :area
  # 登録した世話人。seeds で入れた猫は登録者が分からないので空でもよい
  belongs_to :user, optional: true
  has_many :sightings, dependent: :nullify
  validates :name, presence: { message: "呼び名を入力してください" }
  validates :sex, inclusion: { in: SEXES, message: "性別を選んでください" }
end
