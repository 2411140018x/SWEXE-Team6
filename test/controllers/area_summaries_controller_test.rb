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

  test "市の職員は、地区ごとの猫の数・耳先カット・被害報告件数と合計の表を見られる" do
    build_summary_data
    sign_in_as(users(:city))
    get area_summaries_url

    assert_response :success
    assert_select "h1", "地区ごとの集計"
    # 行の順番は地区のID順。fixture のIDは自動で決まるので、ここでは地区名で行を探して比べる
    rows = table_cells("tbody tr").index_by(&:first)
    assert_equal 3, rows.size
    assert_equal [ "新家中町", "2匹", "1匹", "50.0%", "1件" ], rows["新家中町"]
    assert_equal [ "新庄", "1匹", "0匹", "0.0%", "1件" ], rows["新庄"]
    assert_equal [ "西堤学園町", "0匹", "0匹", "—", "0件" ], rows["西堤学園町"]
    assert_equal [ [ "合計", "3匹", "1匹", "33.3%", "2件" ] ], table_cells("tfoot tr")
  end

  test "被害報告件数に「目撃」は数えない" do
    build_summary_data
    area = areas(:one)
    3.times { Sighting.create!(user: users(:one), area: area, kind: "目撃", description: "見かけた") }
    sign_in_as(users(:city))
    get area_summaries_url

    shinke = table_cells("tbody tr").find { |cells| cells.first == "新家中町" }
    assert_equal "1件", shinke.last
  end

  test "猫が0匹の地区は耳先カット率が「—」になり、エラーにならない" do
    Area.create!(name: "猫のいない地区")
    sign_in_as(users(:city))
    get area_summaries_url

    assert_response :success
    empty_area = table_cells("tbody tr").find { |cells| cells.first == "猫のいない地区" }
    assert_equal [ "猫のいない地区", "0匹", "0匹", "—", "0件" ], empty_area
  end

  test "市の職員のメニューでは「地区ごとの集計」が集計画面へのリンクになっている" do
    sign_in_as(users(:city))
    get area_summaries_url

    assert_select "a.site-menu__link[href=?][aria-current=page]", area_summaries_path, text: "地区ごとの集計"
    assert_select ".site-menu__link--disabled", count: 0
  end

  test "住民のメニューには「地区ごとの集計」が出ない" do
    sign_in_as(users(:one))
    get root_url

    assert_select "a[href=?]", area_summaries_path, count: 0
  end

  test "世話人のアカウントでは見られず、トップへ移動する" do
    sign_in_as(users(:two))
    get area_summaries_url

    assert_redirected_to root_path
    assert_equal "市の職員のみ閲覧できます", flash[:alert]
  end

  private

  # 集計の答えが手で分かるデータを用意する
  #   新家中町：猫2匹（耳先カット1匹）、被害報告1件（ふん尿）
  #   新庄　　：猫1匹（耳先カット0匹）、被害報告1件（鳴き声）＋目撃1件
  #   西堤学園町：猫0匹、報告0件
  def build_summary_data
    areas(:one).update!(name: "新家中町")
    areas(:two).update!(name: "新庄")
    Area.create!(name: "西堤学園町")

    cats(:one).update!(ear_cut: true)
    Cat.create!(area: areas(:one), name: "くろ", sex: "オス", ear_cut: false)
    cats(:two).update!(ear_cut: false)

    sightings(:one).update!(kind: "ふん尿")   # 新家中町
    sightings(:two).update!(kind: "目撃")     # 新庄（被害ではない）
    Sighting.create!(user: users(:one), area: areas(:two), kind: "鳴き声", description: "夜に鳴いている")
  end

  # 表の各行を「セルの文字の配列」にする
  def table_cells(selector)
    css_select(selector).map { |tr| tr.css("th, td").map { |cell| cell.text.strip } }
  end
end
