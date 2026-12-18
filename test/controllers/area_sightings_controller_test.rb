require "test_helper"

class AreaSightingsControllerTest < ActionDispatch::IntegrationTest
  # users(:two) は世話人で、担当地区は areas(:one)
  # sightings(:one) は areas(:one) の報告、sightings(:two) は areas(:two) の報告
  setup do
    @caretaker = users(:two)
  end

  test "ログインしていないとログイン画面に移動する" do
    get area_sightings_url
    assert_redirected_to new_session_path
  end

  test "世話人には担当地区の報告だけが表示される" do
    sign_in_as(@caretaker)
    get area_sightings_url
    assert_response :success
    assert_match sightings(:one).description, response.body
    assert_no_match sightings(:two).description, response.body
  end

  test "新しい報告が上に表示される" do
    sign_in_as(@caretaker)
    users(:one).sightings.create!(area: areas(:one), kind: "目撃", description: "古い報告", created_at: 2.days.ago)
    users(:one).sightings.create!(area: areas(:one), kind: "目撃", description: "新しい報告", created_at: 1.hour.ago)
    get area_sightings_url
    assert_operator response.body.index("新しい報告"), :<, response.body.index("古い報告")
  end

  test "猫の選択肢には担当地区の猫だけが出る" do
    sign_in_as(@caretaker)
    get area_sightings_url
    assert_select "select[name='sighting[cat_id]'] option[value=?]", cats(:one).id.to_s
    assert_select "select[name='sighting[cat_id]'] option[value=?]", cats(:two).id.to_s, count: 0
  end

  test "猫が紐づいていない報告は「未設定」と表示される" do
    sign_in_as(@caretaker)
    sightings(:one).update!(cat: nil)
    get area_sightings_url
    assert_match "猫：未設定", response.body
  end

  test "報告が0件のときはメッセージが出る" do
    sign_in_as(@caretaker)
    Sighting.where(area: areas(:one)).delete_all
    get area_sightings_url
    assert_response :success
    assert_match "この地区への報告はまだありません", response.body
  end

  test "猫と対応状況を更新でき、一覧に戻ってメッセージが出る" do
    sign_in_as(@caretaker)
    sighting = sightings(:one)
    sighting.update!(cat: nil)

    patch area_sighting_url(sighting), params: { sighting: { cat_id: cats(:one).id, status: "確認済" } }

    assert_redirected_to area_sightings_path
    sighting.reload
    assert_equal cats(:one), sighting.cat
    assert_equal "確認済", sighting.status
    follow_redirect!
    assert_match "報告を更新しました", response.body
  end

  test "未確認のまま猫を紐づけると、対応状況は自動で確認済になり、報告者は編集できなくなる" do
    sighting = sightings(:one)
    sighting.update!(cat: nil)
    sign_in_as(@caretaker)

    patch area_sighting_url(sighting), params: { sighting: { cat_id: cats(:one).id, status: "未確認" } }

    sighting.reload
    assert_equal cats(:one), sighting.cat
    assert_equal "確認済", sighting.status
    assert_not sighting.editable?

    # 報告者（住民）が猫を外して地区を変えようとしても、編集できない
    sign_in_as(users(:one))
    patch sighting_url(sighting), params: { sighting: { cat_id: "", area_id: areas(:two).id, kind: "目撃", description: "書き換え" } }
    assert_redirected_to sightings_path
    assert_equal areas(:one), sighting.reload.area
  end

  test "猫を変えずに更新したときや、猫を外したときは、未確認のままにできる" do
    sign_in_as(@caretaker)

    # sightings(:one) は報告者が最初から cats(:one) を選んでいる報告
    patch area_sighting_url(sightings(:one)), params: { sighting: { cat_id: cats(:one).id, status: "未確認" } }
    assert_equal "未確認", sightings(:one).reload.status

    patch area_sighting_url(sightings(:one)), params: { sighting: { cat_id: "", status: "未確認" } }
    assert_nil sightings(:one).reload.cat
    assert_equal "未確認", sightings(:one).status
  end

  test "猫の紐づけを外して未設定に戻せる" do
    sign_in_as(@caretaker)
    patch area_sighting_url(sightings(:one)), params: { sighting: { cat_id: "", status: "対応済" } }
    assert_nil sightings(:one).reload.cat
    assert_equal "対応済", sightings(:one).status
  end

  test "他の地区の猫は紐づけられず、メッセージが出る" do
    sign_in_as(@caretaker)
    patch area_sighting_url(sightings(:one)), params: { sighting: { cat_id: cats(:two).id, status: "確認済" } }
    assert_equal cats(:one), sightings(:one).reload.cat
    assert_equal "未確認", sightings(:one).status
    follow_redirect!
    assert_match "報告と同じ地区の猫を選んでください", response.body
  end

  test "報告の内容や地区は世話人が変えられない" do
    sign_in_as(@caretaker)
    patch area_sighting_url(sightings(:one)), params: { sighting: { status: "確認済", description: "書き換え", area_id: areas(:two).id } }
    assert_equal "庭にふんがあった", sightings(:one).reload.description
    assert_equal areas(:one), sightings(:one).area
  end

  test "他の地区の報告を更新しようとすると404になる" do
    sign_in_as(@caretaker)
    patch area_sighting_url(sightings(:two)), params: { sighting: { status: "対応済" } }
    assert_response :not_found
    assert_equal "未確認", sightings(:two).reload.status
  end

  test "更新した対応状況は、住民の自分の報告一覧と各猫詳細にも反映される" do
    sign_in_as(@caretaker)
    patch area_sighting_url(sightings(:one)), params: { sighting: { cat_id: cats(:one).id, status: "対応済" } }

    sign_in_as(users(:one))
    get sightings_url
    assert_select "td", text: "対応済"
    get cat_url(cats(:one))
    assert_select ".status-badge", text: "対応済"
  end

  test "住民が開くとトップに戻され、メッセージが出る" do
    sign_in_as(users(:one))
    get area_sightings_url
    assert_redirected_to root_path
    follow_redirect!
    assert_match "地区の報告一覧は、世話人のアカウントで利用できます", response.body
  end

  test "市の職員が開くとトップに戻され、更新もできない" do
    sign_in_as(users(:city))
    get area_sightings_url
    assert_redirected_to root_path

    patch area_sighting_url(sightings(:one)), params: { sighting: { status: "対応済" } }
    assert_redirected_to root_path
    assert_equal "未確認", sightings(:one).reload.status
  end

  test "世話人のメニューに地区の報告一覧が出て、開いているときは aria-current が付く" do
    sign_in_as(@caretaker)
    get area_sightings_url
    assert_select "a.site-menu__link[href=?][aria-current=page]", area_sightings_path, text: "地区の報告一覧"
  end

  test "存在しない猫の ID を送っても500にならず、メッセージが出る" do
    sign_in_as(@caretaker)
    patch area_sighting_url(sightings(:one)), params: { sighting: { cat_id: 999_999, status: "確認済" } }
    assert_redirected_to area_sightings_path
    assert_equal cats(:one), sightings(:one).reload.cat
    follow_redirect!
    assert_match "選んだ猫が見つかりません", response.body
  end

  test "担当地区が入っていない世話人には、地区が未登録だと分かるメッセージが出る" do
    @caretaker.update_column(:area_id, nil)
    sign_in_as(@caretaker)
    get area_sightings_url
    assert_redirected_to root_path
    follow_redirect!
    assert_match "担当地区が登録されていません", response.body
  end

  # ===== 報告の写真（Issue #52） =====

  test "写真：写真のある報告は、報告内容の下に写真が小さく出て、押すと大きい写真が新しいタブで開く" do
    sightings(:one).photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    sign_in_as(@caretaker)
    get area_sightings_url

    assert_select "##{ActionView::RecordIdentifier.dom_id(sightings(:one))}" do
      assert_select "a.sighting-photo[target=_blank][rel=noopener][aria-label=?]", "報告の写真を大きく見る（新しいタブで開きます）" do
        assert_select "img.sighting-photo__image[alt='']"
      end
    end
  end

  test "写真：写真の無い報告には、写真は出ない" do
    sign_in_as(@caretaker)
    get area_sightings_url

    assert_response :success
    assert_select ".sighting-photo", 0
  end

  test "写真：報告が増えても、写真の取得でSQLの回数が増えない（N+1にならない）" do
    sightings(:one).photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    sign_in_as(@caretaker)
    count_queries = lambda do
      queries = 0
      counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get area_sightings_url }
      queries
    end
    count_queries.call # 1回目は準備の読み込みが入るので数えない

    before = count_queries.call
    2.times do |i|
      s = users(:one).sightings.create!(area: areas(:one), kind: "目撃", description: "写真付き#{i}")
      s.photo.attach(io: file_fixture("cat_portrait.jpg").open, filename: "cat_portrait.jpg")
    end
    after = count_queries.call

    assert_select ".sighting-photo", 3
    assert_equal before, after
  end
end
