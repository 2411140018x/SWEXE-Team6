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

  # ===== 猫台帳一覧の検索・絞り込み（Issue #48） =====

  # 答えが分かる猫だけにして確かめる
  def setup_search_cats
    Cat.destroy_all
    @mike      = Cat.create!(area: areas(:one), name: "みけ",     features: "三毛・しっぽが短い", sex: "メス", ear_cut: true)
    @kuro      = Cat.create!(area: areas(:one), name: "くろ",     features: "黒猫・首元に白い毛", sex: "オス", ear_cut: false)
    @hachiware = Cat.create!(area: areas(:two), name: "はちわれ", features: "白黒のハチワレ",     sex: "不明", ear_cut: false)
    @kigou     = Cat.create!(area: areas(:two), name: "100%ねこ", features: "記号_入り",          sex: "オス", ear_cut: true)
  end

  def names(relation)
    relation.order(:id).pluck(:name)
  end

  test "キーワードで、呼び名か特徴に含まれる猫を探す" do
    setup_search_cats

    assert_equal [ "くろ" ], names(Cat.keyword_search("くろ")), "呼び名で見つかる"
    assert_equal [ "みけ" ], names(Cat.keyword_search("三毛")), "特徴で見つかる"
    assert_equal [ "くろ", "はちわれ" ], names(Cat.keyword_search("白")), "どちらかに含まれていればよい"
    assert_equal [ "みけ" ], names(Cat.keyword_search("　みけ ")), "前後の空白（全角も）は無視する"
  end

  test "キーワードが空なら、絞り込まない" do
    setup_search_cats

    assert_equal 4, Cat.keyword_search("").count
    assert_equal 4, Cat.keyword_search(nil).count
    assert_equal 4, Cat.keyword_search("   ").count
    assert_equal 4, Cat.keyword_search("　　").count, "全角スペースだけでも空とみなす"
  end

  test "キーワードの % と _ は、文字としてそのまま探す" do
    setup_search_cats

    assert_equal [ "100%ねこ" ], names(Cat.keyword_search("%")), "% だけで全部の猫が出てはいけない"
    assert_equal [ "100%ねこ" ], names(Cat.keyword_search("_")), "_ だけで全部の猫が出てはいけない"
    assert_equal [], names(Cat.keyword_search("み_")), "_ は「どれか1文字」ではない"
  end

  test "地区で絞り込み、数字でない値は無視し、存在しない地区なら0匹" do
    setup_search_cats

    assert_equal [ "みけ", "くろ" ], names(Cat.in_area(areas(:one).id))
    assert_equal [ "みけ", "くろ" ], names(Cat.in_area(areas(:one).id.to_s)), "URLから来る文字の数字でもよい"
    assert_equal [], names(Cat.in_area("999999"))
    assert_equal 4, Cat.in_area("abc").count
    assert_equal 4, Cat.in_area("").count
  end

  test "耳先カットのあり・なしで絞り込み、決まっていない値は無視する" do
    setup_search_cats

    assert_equal [ "みけ", "100%ねこ" ], names(Cat.with_ear_cut("yes"))
    assert_equal [ "くろ", "はちわれ" ], names(Cat.with_ear_cut("no"))
    assert_equal 4, Cat.with_ear_cut("abc").count
    assert_equal 4, Cat.with_ear_cut(nil).count
  end

  test "性別で絞り込み、オス・メス・不明以外は無視する" do
    setup_search_cats

    assert_equal [ "くろ", "100%ねこ" ], names(Cat.with_sex("オス"))
    assert_equal [ "はちわれ" ], names(Cat.with_sex("不明"))
    assert_equal 4, Cat.with_sex("雄").count
  end

  test "search は4つの条件をすべて満たす猫だけを返し、何も指定しなければ全部の猫" do
    setup_search_cats

    assert_equal [ "はちわれ" ], names(Cat.search(keyword: "白", area_id: areas(:two).id))
    assert_equal [ "くろ" ], names(Cat.search(ear_cut: "no", sex: "オス"))
    assert_equal [], names(Cat.search(area_id: areas(:one).id, ear_cut: "yes", sex: "オス"))
    assert_equal 4, Cat.search.count
  end

  test "ちょうど5MBの写真は保存できる" do
    cat = new_cat
    cat.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    cat.photo.blob.byte_size = 5.megabytes

    assert cat.valid?
  end
end
