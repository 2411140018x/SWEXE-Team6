require "test_helper"

# 世話の記録（ストーリー2）
# users(:two) は世話人で、担当地区は areas(:one)。cats(:one) は areas(:one)、cats(:two) は areas(:two) の猫
class CareLogsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @cat = cats(:one)
    @caretaker = users(:two)
  end

  # ===== 詳細画面での表示 =====

  test "詳細画面に、その猫の世話の記録が実施日の新しい順に、実施日・種類・メモつきで表示される" do
    @cat.care_logs.destroy_all
    @cat.care_logs.create!(user: @caretaker, kind: "通院", done_on: Date.new(2026, 11, 1), note: "古い記録")
    @cat.care_logs.create!(user: @caretaker, kind: "不妊手術", done_on: Date.new(2026, 12, 5), note: "新しい記録")
    sign_in_as(users(:one))
    get cat_url(@cat)

    assert_response :success
    assert_select "h2", "世話の記録"
    notes = css_select(".care-log__note").map { |e| e.text.strip }
    assert_equal [ "新しい記録", "古い記録" ], notes
    assert_select ".care-log__date", text: "2026/12/05"
    assert_select ".care-log__kind", text: "不妊手術"
    assert_select ".care-log__kind", text: "通院"
  end

  test "ほかの猫の世話の記録は表示されない" do
    cats(:two).care_logs.create!(user: @caretaker, kind: "給餌", done_on: Date.new(2026, 12, 1), note: "別の猫の記録")
    sign_in_as(users(:one))
    get cat_url(@cat)

    assert_select ".care-log__note", text: "別の猫の記録", count: 0
  end

  test "記録が1件も無い猫は「世話の記録はまだありません」と表示される" do
    @cat.care_logs.destroy_all
    sign_in_as(users(:one))
    get cat_url(@cat)

    assert_response :success
    assert_select ".care-log", 0
    assert_select ".care-logs__empty", "世話の記録はまだありません"
  end

  test "担当地区の猫の詳細画面では、世話人に記録の追加フォームが出る" do
    sign_in_as(@caretaker)
    get cat_url(@cat)

    assert_select "form[action=?]", cat_care_logs_path(@cat) do
      assert_select "select[name='care_log[kind]'] option", text: "不妊手術"
      assert_select "input[type=date][name='care_log[done_on]'][value=?]", CareLog.today.iso8601
      assert_select "textarea[name='care_log[note]']"
    end
  end

  test "担当地区以外の猫の詳細画面や、住民・市の職員には追加フォームが出ない" do
    sign_in_as(@caretaker)
    get cat_url(cats(:two))
    assert_select "form[action=?]", cat_care_logs_path(cats(:two)), count: 0

    [ users(:one), users(:city) ].each do |user|
      sign_in_as(user)
      get cat_url(@cat)
      assert_response :success
      assert_select "form[action=?]", cat_care_logs_path(@cat), count: 0
    end
  end

  # ===== 記録の追加 =====

  test "世話人が記録を追加すると、記録者が入り、詳細画面に戻ってメッセージと記録が表示される" do
    sign_in_as(@caretaker)
    done_on = CareLog.today - 1

    assert_difference "@cat.care_logs.count", 1 do
      post cat_care_logs_url(@cat), params: { care_log: { kind: "不妊手術", done_on: done_on.iso8601, note: "動物病院で手術" } }
    end

    care_log = CareLog.order(:id).last
    assert_redirected_to cat_path(@cat)
    assert_equal "不妊手術", care_log.kind
    assert_equal done_on, care_log.done_on
    assert_equal "動物病院で手術", care_log.note
    assert_equal @cat, care_log.cat
    assert_equal @caretaker, care_log.user

    follow_redirect!
    assert_match "世話の記録を追加しました", response.body
    assert_select ".care-log__note", text: "動物病院で手術"
  end

  test "送信データに別の猫や別の記録者を混ぜても、URLの猫とログイン中の世話人で記録される" do
    sign_in_as(@caretaker)
    post cat_care_logs_url(@cat), params: {
      care_log: { kind: "給餌", done_on: CareLog.today.iso8601, cat_id: cats(:two).id, user_id: users(:one).id }
    }

    care_log = CareLog.order(:id).last
    assert_equal @cat, care_log.cat
    assert_equal @caretaker, care_log.user
  end

  test "種類を選んでいない・実施日が空だと保存されず、入力内容を残してメッセージが出る" do
    sign_in_as(@caretaker)

    assert_no_difference "CareLog.count" do
      post cat_care_logs_url(@cat), params: { care_log: { kind: "", done_on: "", note: "メモは残る" } }
    end

    assert_response :unprocessable_entity
    assert_select ".cat-form__errors li", text: "種類を選んでください"
    assert_select ".cat-form__errors li", text: "実施日を入力してください"
    # textarea は先頭に改行が入ることがあるので、正規表現で中身を確認する
    assert_select "textarea[name='care_log[note]']", text: /メモは残る/
    # エラーで再表示しても、詳細画面のほかの部分はそのまま出る
    assert_select "h1", @cat.name
  end

  test "実施日が未来だと保存されず、メッセージが出る" do
    sign_in_as(@caretaker)

    assert_no_difference "CareLog.count" do
      post cat_care_logs_url(@cat), params: { care_log: { kind: "給餌", done_on: (CareLog.today + 1).iso8601 } }
    end

    assert_response :unprocessable_entity
    assert_select ".cat-form__errors li", text: "実施日に未来の日付は指定できません"
  end

  test "担当地区以外の猫には、URLを直接送信しても記録できず404になる" do
    sign_in_as(@caretaker)

    assert_no_difference "CareLog.count" do
      post cat_care_logs_url(cats(:two)), params: { care_log: { kind: "給餌", done_on: CareLog.today.iso8601 } }
    end

    assert_response :not_found
  end

  test "住民・市の職員は送信しても記録されず、トップに戻されてメッセージが出る" do
    [ users(:one), users(:city) ].each do |user|
      sign_in_as(user)

      assert_no_difference "CareLog.count" do
        post cat_care_logs_url(@cat), params: { care_log: { kind: "給餌", done_on: CareLog.today.iso8601 } }
      end

      assert_redirected_to root_path
      assert_equal "世話の記録は、世話人のアカウントで利用できます", flash[:alert]
    end
  end

  test "担当地区が入っていない世話人には、地区が未登録だと分かるメッセージが出る" do
    @caretaker.update_column(:area_id, nil)
    sign_in_as(@caretaker)

    assert_no_difference "CareLog.count" do
      post cat_care_logs_url(@cat), params: { care_log: { kind: "給餌", done_on: CareLog.today.iso8601 } }
    end

    assert_redirected_to root_path
    assert_equal "担当地区が登録されていません。市の担当者に地区の登録を依頼してください", flash[:alert]
  end

  test "ログインしていないと、送信してもログイン画面に移動する" do
    assert_no_difference "CareLog.count" do
      post cat_care_logs_url(@cat), params: { care_log: { kind: "給餌", done_on: CareLog.today.iso8601 } }
    end

    assert_redirected_to new_session_path
  end
end
