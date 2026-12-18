require "test_helper"

class CatsControllerTest < ActionDispatch::IntegrationTest
  test "ログインしていると、登録されている猫がカードで表示される" do
    sign_in_as(users(:one))
    get cats_url

    assert_response :success
    assert_select "h1", "猫台帳一覧"
    assert_select ".cat-card", Cat.count
    assert_select ".cat-card", text: /#{cats(:one).area.name}/
    assert_select ".cat-card dd", text: "なし"
  end

  test "ログインしていなくても猫台帳一覧を見られ、メニューには「ログイン」が出る" do
    get cats_url

    assert_response :success
    assert_select ".cat-card", Cat.count
    assert_select "a.site-menu__link[href=?]", new_session_path, text: "ログイン"
    assert_select "a[href=?]", new_sighting_path, count: 0
  end

  test "猫が0匹のときはメッセージを表示し、エラーにならない" do
    # 報告に紐づいた猫もあるので、dependent: :nullify が効く destroy_all で消す
    Cat.destroy_all
    sign_in_as(users(:one))
    get cats_url

    assert_response :success
    assert_select ".cat-card", 0
    assert_select "p", "登録された猫はいません"
  end

  test "メニューの猫台帳一覧が一覧画面へのリンクになっている" do
    sign_in_as(users(:one))
    get cats_url

    assert_select "a.site-menu__link[href=?][aria-current=page]", cats_path, text: "猫台帳一覧"
    assert_select ".site-menu__link--disabled", text: /猫台帳一覧/, count: 0
  end

  test "一覧の各カードが、その猫の詳細画面へのリンクになっている" do
    sign_in_as(users(:one))
    get cats_url

    assert_select "a.cat-card__link", Cat.count
    Cat.find_each do |cat|
      assert_select "a.cat-card__link[href=?]", cat_path(cat)
    end
  end

  # ===== 一覧・詳細の写真（Issue #43） =====

  def attach_photo(cat, file = "cat_landscape.jpg")
    cat.photo.attach(io: file_fixture(file).open, filename: file)
  end

  test "一覧では、写真がある猫は写真を、無い猫は「写真なし」の枠を表示する" do
    attach_photo(cats(:one))
    get cats_url

    assert_select ".cat-card img.cat-card__photo--image", 1
    # カードのリンクの中に呼び名があるので、写真の alt は空にして読み上げで名前を繰り返さない
    assert_select ".cat-card img.cat-card__photo--image[alt='']"
    assert_select ".cat-card div.cat-card__photo", text: "写真なし", count: Cat.count - 1
  end

  test "一覧の写真は、猫が増えてもSQLの回数が増えない（N+1にならない）" do
    attach_photo(cats(:one))
    count_queries = lambda do
      queries = 0
      counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get cats_url }
      queries
    end
    count_queries.call # 1回目は準備の読み込みが入るので数えない

    before = count_queries.call
    2.times { |i| attach_photo(Cat.create!(area: areas(:one), name: "写真ねこ#{i}", sex: "不明"), "cat_portrait.jpg") }
    after = count_queries.call

    assert_select ".cat-card img.cat-card__photo--image", 3
    assert_equal before, after
  end

  test "詳細画面では、写真がある猫は「〇〇の写真」という代わりの文字つきで写真を表示する" do
    cat = cats(:one)
    attach_photo(cat, "cat_portrait.jpg")
    sign_in_as(users(:one))
    get cat_url(cat)

    assert_select "img.cat-detail__photo--image[alt=?]", "#{cat.name}の写真"
    assert_select "div.cat-detail__photo", count: 0
  end

  test "詳細画面では、写真が無い猫は今までどおり「写真なし」の枠を表示する" do
    sign_in_as(users(:one))
    get cat_url(cats(:two))

    assert_select "div.cat-detail__photo", text: "写真なし"
    assert_select "img.cat-detail__photo--image", count: 0
  end

  # ===== 各猫詳細画面 =====

  test "詳細画面に、呼び名・性別・耳先カット・地区・特徴が表示される" do
    cat = cats(:one)
    cat.update!(name: "みけ", sex: "メス", ear_cut: true, features: "三毛・しっぽが短い")
    sign_in_as(users(:one))
    get cat_url(cat)

    assert_response :success
    assert_select "h1", "みけ"
    assert_select ".cat-detail__info dd", text: "メス"
    assert_select ".cat-detail__info dd", text: "あり"
    assert_select ".cat-detail__info dd", text: cat.area.name
    assert_select ".cat-detail__info dd", text: "三毛・しっぽが短い"
    assert_select "a[href=?]", cats_path, text: /猫台帳一覧に戻る/
  end

  test "詳細の報告の欄で、写真のある報告には写真が出て、押すと大きい写真が開く（Issue #51）" do
    cat = cats(:one)
    cat.sightings.destroy_all
    with_photo = cat.sightings.create!(user: users(:one), area: cat.area, kind: "目撃", description: "写真ありの報告")
    with_photo.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    cat.sightings.create!(user: users(:one), area: cat.area, kind: "鳴き声", description: "写真なしの報告")
    sign_in_as(users(:one))
    get cat_url(cat)

    assert_select ".cat-report", 2
    assert_select ".cat-report", text: /写真ありの報告/ do
      assert_select "a.sighting-photo[target=_blank] img.sighting-photo__image"
    end
    assert_select ".cat-report", text: /写真なしの報告/ do
      assert_select ".sighting-photo", 0
    end
  end

  test "詳細の報告の写真は、報告が増えてもSQLの回数が増えない（N+1にならない）" do
    cat = cats(:one)
    cat.sightings.destroy_all
    sign_in_as(users(:one))
    add_report = lambda do |i|
      s = cat.sightings.create!(user: users(:one), area: cat.area, kind: "目撃", description: "写真付き#{i}")
      s.photo.attach(io: file_fixture("cat_portrait.jpg").open, filename: "cat_portrait.jpg")
    end
    count_queries = lambda do
      queries = 0
      counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get cat_url(cat) }
      queries
    end
    add_report.call(0)
    count_queries.call # 1回目は準備の読み込みが入るので数えない

    before = count_queries.call
    2.times { |i| add_report.call(i + 1) }
    after = count_queries.call

    assert_select ".sighting-photo", 3
    assert_equal before, after
  end

  test "その猫への報告が、新しい順に日本時間の日時・対応状況・種類・内容つきで表示される" do
    cat = cats(:one)
    cat.sightings.destroy_all
    cat.sightings.create!(user: users(:one), area: cat.area, kind: "目撃", description: "古い報告",
                          status: "対応済", created_at: Time.utc(2026, 11, 1, 3, 0))
    cat.sightings.create!(user: users(:two), area: cat.area, kind: "鳴き声", description: "新しい報告",
                          status: "未確認", created_at: Time.utc(2026, 11, 27, 15, 30))
    sign_in_as(users(:one))
    get cat_url(cat)

    assert_response :success
    descriptions = css_select(".cat-report__description").map { |e| e.text.strip }
    assert_equal [ "新しい報告", "古い報告" ], descriptions

    # UTC 2026/11/27 15:30 は日本時間で 11/28 00:30
    assert_select ".cat-report__time", text: "2026/11/28 00:30"
    assert_select ".status-badge.status-badge--unconfirmed", text: "未確認"
    assert_select ".status-badge.status-badge--done", text: "対応済"
    assert_select ".cat-report__kind", text: "鳴き声"
  end

  test "ほかの猫への報告は表示されない" do
    other_cat = cats(:two)
    other_cat.sightings.create!(user: users(:one), area: other_cat.area, kind: "目撃", description: "別の猫の報告")
    sign_in_as(users(:one))
    get cat_url(cats(:one))

    assert_select ".cat-report__description", text: "別の猫の報告", count: 0
  end

  test "報告が1件も無い猫は「この猫への報告はまだありません」と表示される" do
    cat = cats(:one)
    cat.sightings.destroy_all
    sign_in_as(users(:one))
    get cat_url(cat)

    assert_response :success
    assert_select ".cat-report", 0
    assert_select "p", "この猫への報告はまだありません"
  end

  test "特徴が空の猫は、特徴に「未登録」と表示される" do
    cat = cats(:one)
    cat.update!(features: "")
    sign_in_as(users(:one))
    get cat_url(cat)

    assert_response :success
    assert_select ".cat-detail__info dd", text: "未登録"
  end

  test "詳細画面は、ログインしていないとログイン画面に移動する" do
    get cat_url(cats(:one))

    assert_redirected_to new_session_path
  end

  test "存在しない猫のIDを開くと404になり、500エラーにならない" do
    sign_in_as(users(:one))
    get cat_url(id: Cat.maximum(:id).to_i + 1)

    assert_response :not_found
  end

  # ===== 猫の登録（世話人用） =====
  # users(:two) は世話人で、担当地区は areas(:one)

  test "世話人には、メニューと猫台帳一覧に「猫を登録する」が出る" do
    sign_in_as(users(:two))
    get cats_url

    assert_select "a.site-menu__link[href=?]", new_cat_path, text: "猫を登録する"
    assert_select "a.cat-index__new-link[href=?]", new_cat_path
  end

  test "住民・未ログインのときは「猫を登録する」が出ない" do
    get cats_url
    assert_select "a[href=?]", new_cat_path, count: 0

    sign_in_as(users(:one))
    get cats_url
    assert_select "a[href=?]", new_cat_path, count: 0
  end

  test "登録画面に、世話人の担当地区が表示される" do
    sign_in_as(users(:two))
    get new_cat_url

    assert_response :success
    assert_select "h1", "猫を登録する"
    assert_select ".cat-form__area", text: /#{areas(:one).name}/
    assert_select "select[name='cat[sex]'] option", text: "メス"
  end

  test "世話人が猫を登録すると、担当地区と登録者が入り、詳細画面に移動してメッセージが出る" do
    sign_in_as(users(:two))

    assert_difference "Cat.count", 1 do
      post cats_url, params: { cat: { name: "しろ", features: "白猫・青い目", sex: "メス", ear_cut: "1" } }
    end

    cat = Cat.order(:id).last
    assert_redirected_to cat_path(cat)
    assert_equal "しろ", cat.name
    assert_equal "白猫・青い目", cat.features
    assert cat.ear_cut
    assert_equal areas(:one), cat.area
    assert_equal users(:two), cat.user

    follow_redirect!
    assert_match "猫を登録しました", response.body
  end

  test "送信データに別の地区や別の登録者を混ぜても、担当地区とログイン中の世話人で登録される" do
    sign_in_as(users(:two))
    post cats_url, params: { cat: { name: "しろ", sex: "オス", area_id: areas(:two).id, user_id: users(:one).id } }

    cat = Cat.order(:id).last
    assert_equal areas(:one), cat.area
    assert_equal users(:two), cat.user
  end

  test "呼び名が空・性別を選んでいないと保存されず、入力内容を残してメッセージが出る" do
    sign_in_as(users(:two))

    assert_no_difference "Cat.count" do
      post cats_url, params: { cat: { name: "", features: "黒猫", sex: "" } }
    end

    assert_response :unprocessable_entity
    assert_select ".cat-form__errors li", text: "呼び名を入力してください"
    assert_select ".cat-form__errors li", text: "性別を選んでください"
    assert_select "input[name='cat[features]'][value=?]", "黒猫"
  end

  test "登録した猫は、報告フォームと地区の報告一覧の猫の選択肢に出る" do
    sign_in_as(users(:two))
    post cats_url, params: { cat: { name: "しろ", sex: "メス" } }
    cat = Cat.order(:id).last

    get new_sighting_url
    assert_select "select[name='sighting[cat_id]'] option[value=?]", cat.id.to_s
    get area_sightings_url
    assert_select "select[name='sighting[cat_id]'] option[value=?]", cat.id.to_s
  end

  test "住民・市の職員は登録画面を開けず、送信しても登録されない" do
    [ users(:one), users(:city) ].each do |user|
      sign_in_as(user)
      get new_cat_url
      assert_redirected_to root_path
      assert_equal "猫の登録は、世話人のアカウントで利用できます", flash[:alert]

      assert_no_difference "Cat.count" do
        post cats_url, params: { cat: { name: "しろ", sex: "メス" } }
      end
      assert_redirected_to root_path
    end
  end

  test "担当地区が入っていない世話人には、地区が未登録だと分かるメッセージが出る" do
    users(:two).update_column(:area_id, nil)
    sign_in_as(users(:two))
    get new_cat_url

    assert_redirected_to root_path
    assert_equal "担当地区が登録されていません。市の担当者に地区の登録を依頼してください", flash[:alert]
  end

  # ===== 登録フォームの写真（Issue #43） =====

  test "登録画面に、画像だけを選べる写真の欄があり、ファイルを送れるフォームになっている" do
    sign_in_as(users(:two))
    get new_cat_url

    assert_select "form[enctype='multipart/form-data']"
    assert_select "input[type=file][name='cat[photo]'][accept=?]", "image/jpeg,image/png,image/webp"
    assert_select "label[for=cat_photo]", text: "写真（任意）"
    # 最初に開いたときは「もう一度選んで」の案内は出さない
    assert_select ".cat-form__hint--warning", count: 0
  end

  test "登録画面の写真の欄に、位置情報を消してから選ぶよう案内が出て、読み上げでも伝わる" do
    sign_in_as(users(:two))
    get new_cat_url

    assert_select "#cat-photo-location-hint", text: /撮影場所の位置情報は消してから選んでください/
    assert_select "input[type=file][name='cat[photo]'][aria-describedby=?]", "cat-photo-hint cat-photo-location-hint"
  end

  test "写真を選んで登録すると、写真付きで保存され、詳細画面に移動する" do
    sign_in_as(users(:two))

    assert_difference "Cat.count", 1 do
      post cats_url, params: { cat: { name: "しろ", sex: "メス", photo: fixture_file_upload("cat_landscape.jpg", "image/jpeg") } }
    end

    cat = Cat.order(:id).last
    assert_redirected_to cat_path(cat)
    assert cat.photo.attached?
    assert_equal "cat_landscape.jpg", cat.photo.filename.to_s
  end

  test "写真を選ばなくても登録できる" do
    sign_in_as(users(:two))
    post cats_url, params: { cat: { name: "しろ", sex: "メス" } }

    cat = Cat.order(:id).last
    assert_redirected_to cat_path(cat)
    assert_not cat.photo.attached?
  end

  test "画像以外のファイルを選ぶと登録されず、エラー画面にならずにメッセージと案内が出る" do
    sign_in_as(users(:two))
    text_file = Rack::Test::UploadedFile.new(StringIO.new("これは画像ではありません"), "text/plain", original_filename: "not_image.txt")

    assert_no_difference [ "Cat.count", "ActiveStorage::Blob.count" ] do
      post cats_url, params: { cat: { name: "しろ", sex: "メス", photo: text_file } }
    end

    assert_response :unprocessable_entity
    assert_select ".cat-form__errors li", text: "写真はJPEG・PNG・WebPの画像を選んでください"
    assert_select ".cat-form__hint--warning", text: "写真を選んでいた場合は、写真をもう一度選んでください"
  end

  test "写真以外の入力エラーで出し直したときも、写真をもう一度選ぶよう案内が出る" do
    sign_in_as(users(:two))
    post cats_url, params: { cat: { name: "", sex: "メス", photo: fixture_file_upload("cat_landscape.jpg", "image/jpeg") } }

    assert_response :unprocessable_entity
    assert_select ".cat-form__hint--warning", text: "写真を選んでいた場合は、写真をもう一度選んでください"
  end

  test "ログインしていないと、登録画面はログイン画面に移動する" do
    get new_cat_url
    assert_redirected_to new_session_path

    assert_no_difference "Cat.count" do
      post cats_url, params: { cat: { name: "しろ", sex: "メス" } }
    end
    assert_redirected_to new_session_path
  end

  # ===== 猫台帳一覧の検索・絞り込み（Issue #48） =====

  # 答えが分かる猫だけにして確かめる
  def setup_search_cats
    Cat.destroy_all
    Cat.create!(area: areas(:one), name: "みけ",     features: "三毛・しっぽが短い", sex: "メス", ear_cut: true)
    Cat.create!(area: areas(:one), name: "くろ",     features: "黒猫・首元に白い毛", sex: "オス", ear_cut: false)
    Cat.create!(area: areas(:two), name: "はちわれ", features: "白黒のハチワレ",     sex: "不明", ear_cut: false)
  end

  def card_names
    css_select(".cat-card__name").map { |e| e.text.strip }
  end

  test "キーワードで絞り込むと、呼び名か特徴に含まれる猫だけがカードで出る" do
    setup_search_cats
    get cats_url, params: { keyword: "白" }

    assert_response :success
    assert_equal [ "くろ", "はちわれ" ], card_names
  end

  test "地区・耳先カット・性別とキーワードを組み合わせると、すべてを満たす猫だけが出る" do
    setup_search_cats

    get cats_url, params: { area_id: areas(:one).id, ear_cut: "no" }
    assert_equal [ "くろ" ], card_names

    get cats_url, params: { keyword: "白", sex: "不明" }
    assert_equal [ "はちわれ" ], card_names

    get cats_url, params: { area_id: areas(:two).id, ear_cut: "yes" }
    assert_equal [], card_names
  end

  test "条件を何も指定しない・空のまま検索すると、すべての猫が出る" do
    setup_search_cats
    get cats_url, params: { keyword: "", area_id: "", ear_cut: "", sex: "" }

    assert_equal [ "みけ", "くろ", "はちわれ" ], card_names
  end

  test "存在しない地区や決まっていない値、配列をURLに入れても500にならない" do
    setup_search_cats

    get cats_url, params: { area_id: "999999" }
    assert_response :success
    assert_equal [], card_names

    get cats_url, params: { area_id: "abc", ear_cut: "abc", sex: "雄" }
    assert_response :success
    assert_equal 3, card_names.size, "決まっていない値は無視して、全部の猫を出す"

    get cats_url, params: { keyword: [ "a", "b" ], sex: { x: "1" } }
    assert_response :success
    assert_equal 3, card_names.size, "配列やハッシュの値は受け取らない"
  end

  # ----- 検索フォーム -----

  test "一覧の上に、ラベル付きのキーワード欄と3つのプルダウン（最初は「指定なし」）、絞り込み検索ボタンがある" do
    get cats_url

    assert_select "form.cat-search[method=get][action=?][role=search]", cats_path do
      assert_select "label[for=keyword]", "キーワード"
      assert_select "input[type=search][name=keyword]"
      assert_select "label[for=area_id]", "地区"
      assert_select "label[for=ear_cut]", "耳先カット"
      assert_select "label[for=sex]", "性別"
      %w[area_id ear_cut sex].each do |name|
        assert_select "select[name=#{name}] option:first-child[value='']", "指定なし"
      end
      assert_select "select[name=area_id] option[value=?]", areas(:one).id.to_s
      assert_select "select[name=ear_cut] option[value=yes]", "あり"
      assert_select "select[name=ear_cut] option[value=no]", "なし"
      assert_select "select[name=sex] option[value=?]", "不明"
      assert_select "button[type=submit]:not([name])", text: /絞り込み検索/
    end
  end

  test "検索したあとも、入力したキーワードと選んだ条件がフォームに残っている" do
    setup_search_cats
    get cats_url, params: { keyword: "白", area_id: areas(:two).id, ear_cut: "no", sex: "不明" }

    assert_select "input[name=keyword][value=?]", "白"
    assert_select "select[name=area_id] option[selected][value=?]", areas(:two).id.to_s
    assert_select "select[name=ear_cut] option[selected][value=no]"
    assert_select "select[name=sex] option[selected][value=?]", "不明"
  end

  test "条件を入れて検索すると、見つかった数と「条件をクリア」が出る" do
    setup_search_cats
    get cats_url, params: { keyword: "白" }

    assert_select ".cat-search__count", "2匹見つかりました"
    assert_select "a.cat-search__clear[href=?]", cats_path, text: "条件をクリア"
  end

  test "検索で0匹のときは「条件に合う猫はいません」と出し、「登録された猫はいません」は出さない" do
    setup_search_cats
    get cats_url, params: { keyword: "存在しない猫" }

    assert_response :success
    assert_select ".cat-search__count", "条件に合う猫はいません"
    assert_select ".cat-card", 0
    assert_select ".cat-index__empty", 0
  end

  test "条件なしで開いたときは、見つかった数も「条件をクリア」も出さない" do
    setup_search_cats
    get cats_url

    assert_select ".cat-search__count", 0
    assert_select ".cat-search__clear", 0
    assert_equal 3, card_names.size
  end

  test "ログインしていなくても検索できる" do
    setup_search_cats
    get cats_url, params: { keyword: "三毛" }

    assert_response :success
    assert_equal [ "みけ" ], card_names
  end
end
