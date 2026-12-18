require "test_helper"

class SightingTest < ActiveSupport::TestCase
  test "猫が空でも、地区・種類・内容があれば保存できる" do
    sighting = users(:one).sightings.new(area: areas(:one), kind: "目撃", description: "白い猫を見た")
    assert sighting.valid?
    assert_equal "未確認", sighting.status
  end

  test "地区・種類・内容が空だと保存できない" do
    sighting = users(:one).sightings.new
    assert_not sighting.valid?
    assert_includes sighting.errors[:area], "地区を選んでください（猫を選んだ場合は自動で入ります）"
    assert_includes sighting.errors[:kind], "報告の種類を選んでください"
    assert_includes sighting.errors[:description], "報告内容を記入してください"
  end

  test "報告がある猫を削除すると、報告は残り猫は未設定に戻る" do
    sighting = sightings(:one)
    cat = sighting.cat

    assert cat.destroy
    assert_nil sighting.reload.cat_id
  end

  test "報告がある地区は削除できない" do
    # 猫がいない地区で試す（猫がいる地区は cats の制約でも消せないため）
    area = Area.create!(name: "テスト地区")
    users(:one).sightings.create!(area: area, kind: "目撃", description: "見かけた")

    assert_not area.destroy
    assert Area.exists?(area.id)
  end

  test "報告と違う地区の猫は紐づけられない" do
    sighting = sightings(:one) # 地区は areas(:one)
    sighting.cat = cats(:two)  # 猫の地区は areas(:two)
    assert_not sighting.valid?
    assert_includes sighting.errors[:cat], "猫は、報告と同じ地区の猫を選んでください"
  end

  test "対応状況は3種類以外にできない" do
    sighting = sightings(:one)
    sighting.status = "保留"
    assert_not sighting.valid?
  end

  test "存在しない猫の ID では保存できない" do
    sighting = sightings(:one)
    sighting.cat_id = 999_999
    assert_not sighting.valid?
    assert_includes sighting.errors[:cat], "選んだ猫が見つかりません"
  end

  # ===== 報告の写真（Issue #51） =====

  def new_sighting
    users(:one).sightings.new(area: areas(:one), kind: "ふん尿", description: "玄関前にふんがあった")
  end

  test "写真は任意で、付けなくても保存できる" do
    sighting = new_sighting
    assert sighting.valid?
    assert_not sighting.photo.attached?
  end

  test "JPEGの写真を1枚付けて保存でき、保存後も写真が残っている" do
    sighting = new_sighting
    sighting.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")

    assert sighting.save
    assert sighting.reload.photo.attached?
    assert_equal "image/jpeg", sighting.photo.blob.content_type
  end

  test "画像以外のファイルは、猫の写真と同じ日本語のメッセージで保存できない" do
    sighting = new_sighting
    sighting.photo.attach(io: StringIO.new("これは画像ではありません"), filename: "not_image.txt")

    assert_not sighting.valid?
    assert_includes sighting.errors[:photo], "写真はJPEG・PNG・WebPの画像を選んでください"
  end

  test "5MBより大きい写真は、猫の写真と同じ日本語のメッセージで保存できない" do
    sighting = new_sighting
    sighting.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    # 大きな写真をリポジトリに入れないよう、小さい写真を「6MBある」ことにして確かめる（猫の写真のテストと同じ）
    sighting.photo.blob.byte_size = 6.megabytes

    assert_not sighting.valid?
    assert_includes sighting.errors[:photo], "写真は5MB以下のファイルを選んでください"
  end

  test "受け付ける種類と大きさは、猫の写真と同じ決まりを使っている" do
    assert_equal Cat::PHOTO_CONTENT_TYPES, Sighting::PHOTO_CONTENT_TYPES
    assert_equal Cat::PHOTO_MAX_SIZE, Sighting::PHOTO_MAX_SIZE
  end
end
