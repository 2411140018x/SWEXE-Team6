require "test_helper"

class CareLogTest < ActiveSupport::TestCase
  test "猫・種類・実施日があれば保存でき、メモは空でもよい" do
    CareLog::KINDS.each do |kind|
      care_log = CareLog.new(cat: cats(:one), user: users(:two), kind: kind, done_on: CareLog.today - 1)
      assert care_log.valid?, "#{kind} で保存できること"
    end
  end

  test "種類が4種類以外、実施日が空だと日本語のメッセージで保存できない" do
    care_log = CareLog.new(cat: cats(:one), user: users(:two), kind: "散歩", done_on: nil)

    assert_not care_log.valid?
    assert_includes care_log.errors[:kind], "種類を選んでください"
    assert_includes care_log.errors[:done_on], "実施日を入力してください"
  end

  test "実施日が未来だと保存できず、今日なら保存できる（日本時間で判断する）" do
    future = CareLog.new(cat: cats(:one), user: users(:two), kind: "給餌", done_on: CareLog.today + 1)
    assert_not future.valid?
    assert_includes future.errors[:done_on], "実施日に未来の日付は指定できません"

    today = CareLog.new(cat: cats(:one), user: users(:two), kind: "給餌", done_on: CareLog.today)
    assert today.valid?
  end

  test "記録は猫と記録した世話人の両方から取り出せる" do
    care_log = care_logs(:one)

    assert_includes cats(:one).care_logs, care_log
    assert_includes users(:two).care_logs, care_log
  end

  test "猫を消すと、その猫の世話の記録も消える" do
    cat = cats(:one)

    assert_difference "CareLog.count", -cat.care_logs.count do
      cat.destroy
    end
  end
end
