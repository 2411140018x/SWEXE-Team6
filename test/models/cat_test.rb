require "test_helper"

class CatTest < ActiveSupport::TestCase
  test "地区・呼び名・性別があれば保存でき、登録した世話人は空でもよい" do
    cat = Cat.new(area: areas(:one), name: "しろ", sex: "不明")
    assert cat.valid?
    assert_nil cat.user
  end

  test "呼び名が空、性別が3種類以外だと日本語のメッセージで保存できない" do
    cat = Cat.new(area: areas(:one), name: "", sex: "")
    assert_not cat.valid?
    assert_includes cat.errors[:name], "呼び名を入力してください"
    assert_includes cat.errors[:sex], "性別を選んでください"
  end

  test "世話人が登録した猫は、その世話人の猫として記録される" do
    cat = users(:two).cats.create!(area: areas(:one), name: "しろ", sex: "メス")
    assert_equal users(:two), cat.user
    assert_includes users(:two).cats, cat
  end
end
