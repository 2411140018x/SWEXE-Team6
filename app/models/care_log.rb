class CareLog < ApplicationRecord
  KINDS = %w[給餌 不妊手術 通院 その他].freeze

  belongs_to :cat
  # 記録した世話人。画面から追加する記録には必ず入る（アカウントが消えたときだけ空になる）
  belongs_to :user, optional: true

  validates :kind, inclusion: { in: KINDS, message: "種類を選んでください" }
  validates :done_on, presence: { message: "実施日を入力してください" }
  validate :done_on_cannot_be_in_the_future

  # アプリの時刻は UTC なので、「今日」は日本時間の日付で判断する（朝9時前に前日扱いにならないように）
  def self.today
    Time.current.in_time_zone("Asia/Tokyo").to_date
  end

  private

  def done_on_cannot_be_in_the_future
    return if done_on.blank?

    errors.add(:done_on, "実施日に未来の日付は指定できません") if done_on > CareLog.today
  end
end
