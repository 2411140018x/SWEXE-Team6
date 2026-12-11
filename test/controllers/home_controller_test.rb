require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "ログインしているとトップ画面を表示できる" do
    sign_in_as(User.take)
    get root_url
    assert_response :success
  end

  test "ログインしていないとログイン画面に移動する" do
    get root_url
    assert_redirected_to new_session_path
  end

  test "住民でログインすると、トップとメニューに報告の機能が出る" do
    sign_in_as(users(:one))
    get root_url
    assert_select "h1", "トップ"
    assert_select "main a[href=?]", new_sighting_path
    assert_select "a.site-menu__link[href=?]", new_sighting_path
    assert_select "a.site-menu__link[href=?]", sightings_path
  end

  test "市の職員でログインすると、市の職員用トップになり報告の機能は出ない" do
    sign_in_as(users(:city))
    get root_url
    assert_select "h1", "市の職員用トップ"
    assert_select "a[href=?]", new_sighting_path, count: 0
    # 地区ごとの集計（#38）ができたので、準備中ではなく集計画面へのリンクとして出る
    assert_select "a.site-menu__link[href=?]", area_summaries_path, text: "地区ごとの集計"
    assert_select "main a[href=?]", area_summaries_path, text: "地区ごとの集計を見る"
  end

  test "世話人でログインすると、トップとメニューに地区の報告一覧が出る" do
    sign_in_as(users(:two))
    get root_url
    assert_select "main a[href=?]", area_sightings_path
    assert_select "a.site-menu__link[href=?]", area_sightings_path
    # 猫の登録（#40）も世話人のトップとメニューに出る
    assert_select "main a[href=?]", new_cat_path, text: "猫を登録する"
  end

  test "住民には地区の報告一覧が出ない" do
    sign_in_as(users(:one))
    get root_url
    assert_select "a[href=?]", area_sightings_path, count: 0
  end
end
