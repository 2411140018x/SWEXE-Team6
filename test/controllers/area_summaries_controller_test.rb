require "test_helper"

class AreaSummariesControllerTest < ActionDispatch::IntegrationTest
  test "ログインしていないとログイン画面に移動する" do
    get area_summaries_url

    assert_redirected_to new_session_path
  end

  test "住民のアカウントでは見られず、トップへ移動してメッセージが出る" do
    sign_in_as(users(:one))
    get area_summaries_url

    assert_redirected_to root_path
    follow_redirect!
    assert_select "p", "市の職員のみ閲覧できます"
  end

  test "世話人のアカウントでは見られず、トップへ移動する" do
    sign_in_as(users(:two))
    get area_summaries_url

    assert_redirected_to root_path
    assert_equal "市の職員のみ閲覧できます", flash[:alert]
  end
end
