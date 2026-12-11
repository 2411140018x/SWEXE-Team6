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

  # ===== 写真（Issue #43） =====

  def new_cat
    Cat.new(area: areas(:one), name: "しろ", sex: "不明")
  end

  test "写真は任意で、付けなくても保存できる" do
    cat = new_cat
    assert cat.valid?
    assert_not cat.photo.attached?
  end

  test "JPEGの写真を1枚付けて保存でき、保存後も写真が残っている" do
    cat = new_cat
    cat.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")

    assert cat.save
    assert cat.reload.photo.attached?
    assert_equal "image/jpeg", cat.photo.blob.content_type
  end

  test "画像以外のファイルは、日本語のメッセージで保存できない" do
    cat = new_cat
    cat.photo.attach(io: StringIO.new("これは画像ではありません"), filename: "not_image.txt")

    assert_not cat.valid?
    assert_includes cat.errors[:photo], "写真はJPEG・PNG・WebPの画像を選んでください"
  end

  test "PDFを .jpg に名前だけ変えたファイルも、中身（先頭の目印）で判定してはじく" do
    cat = new_cat
    cat.photo.attach(io: StringIO.new("%PDF-1.4\n%これはPDFです\n"), filename: "fake.jpg", content_type: "image/jpeg")

    assert_not cat.valid?
    assert_includes cat.errors[:photo], "写真はJPEG・PNG・WebPの画像を選んでください"
  end

  test "5MBより大きい写真は、日本語のメッセージで保存できない" do
    cat = new_cat
    cat.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    # 大きな写真をリポジトリに入れないよう、ダウンロードした小さい写真を「6MBある」ことにして確かめる
    cat.photo.blob.byte_size = 6.megabytes

    assert_not cat.valid?
    assert_includes cat.errors[:photo], "写真は5MB以下のファイルを選んでください"
  end

  test "ちょうど5MBの写真は保存できる" do
    cat = new_cat
    cat.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    cat.photo.blob.byte_size = 5.megabytes

    assert cat.valid?
  end
end
