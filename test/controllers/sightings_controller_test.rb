require "test_helper"

class SightingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
  end

  test "ログインしていないとフォームを開けずログイン画面に移動する" do
    get new_sighting_url
    assert_redirected_to new_session_path
  end

  test "ログインしているとフォームを表示できる" do
    sign_in_as(@user)
    get new_sighting_url
    assert_response :success
  end

  test "報告を送ると未確認で保存され、申請完了画面に移動する" do
    sign_in_as(@user)
    assert_difference("Sighting.count", 1) do
      post sightings_url, params: { sighting: { cat_id: "", area_id: areas(:one).id, kind: "鳴き声", description: "夜に鳴いている" } }
    end
    sighting = Sighting.last
    assert_equal @user, sighting.user
    assert_nil sighting.cat
    assert_equal "未確認", sighting.status
    assert_redirected_to complete_sightings_url
  end

  test "猫を選ぶと地区はその猫の地区になる" do
    sign_in_as(@user)
    post sightings_url, params: { sighting: { cat_id: cats(:two).id, area_id: areas(:one).id, kind: "目撃", description: "見かけた" } }
    assert_equal cats(:two).area, Sighting.last.area
  end

  test "空欄があると保存せずにフォームをエラー付きで表示する" do
    sign_in_as(@user)
    assert_no_difference("Sighting.count") do
      post sightings_url, params: { sighting: { cat_id: "", area_id: "", kind: "", description: "" } }
    end
    assert_response :unprocessable_entity
    assert_match "報告内容を記入してください", response.body
  end

  # ===== 猫を選んだときの写真（Issue #43） =====

  test "猫の選択肢に、写真がある猫だけ写真のURLが付き、写真を出す欄がある" do
    cats(:one).photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    sign_in_as(@user)
    get new_sighting_url

    assert_select "[data-controller='cat-photo-preview']" do
      assert_select "select[name='sighting[cat_id]'][data-cat-photo-preview-target=select][data-action=?]", "cat-photo-preview#update"
      assert_select "option[value='']", text: "わからない"
      assert_select "option[value=?][data-photo-url]", cats(:one).id.to_s
      assert_select "option[value=?]:not([data-photo-url])", cats(:two).id.to_s
      # 最初は「わからない」なので、写真も「写真なし」も隠しておく（JavaScriptで切り替える）
      assert_select "img[data-cat-photo-preview-target=image][hidden]"
      assert_select "[data-cat-photo-preview-target=empty][hidden]", text: "写真なし"
    end

    # data-photo-url は、その猫の写真を表示できるURLになっている
    url = css_select("option[value='#{cats(:one).id}']").first["data-photo-url"]
    get url
    assert_response :redirect
  end

  test "入力エラーで出し直したときも、選んでいた猫が選ばれたままになる（写真もそれに合わせて出る）" do
    cats(:one).photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    sign_in_as(@user)
    post sightings_url, params: { sighting: { cat_id: cats(:one).id, kind: "", description: "" } }

    assert_response :unprocessable_entity
    assert_select "option[value=?][selected][data-photo-url]", cats(:one).id.to_s
  end

  test "申請完了画面を表示できる" do
    sign_in_as(@user)
    get complete_sightings_url
    assert_response :success
  end

  test "一覧：ログインしていないとログイン画面に移動する" do
    get sightings_url
    assert_redirected_to new_session_path
  end

  test "一覧：自分の報告だけが表示され、他のユーザーの報告は表示されない" do
    sign_in_as(@user)
    get sightings_url
    assert_response :success
    assert_match sightings(:one).description, response.body
    assert_no_match sightings(:two).description, response.body
  end

  test "一覧：新しい報告が上に表示される" do
    sign_in_as(@user)
    @user.sightings.create!(area: areas(:one), kind: "目撃", description: "古い報告", created_at: 2.days.ago)
    @user.sightings.create!(area: areas(:one), kind: "目撃", description: "新しい報告", created_at: 1.hour.ago)
    get sightings_url
    assert_operator response.body.index("新しい報告"), :<, response.body.index("古い報告")
  end

  test "一覧：猫が紐づいていない報告は「未設定」と表示され、対応状況も表示される" do
    sign_in_as(users(:two))
    get sightings_url
    assert_response :success
    assert_match "未設定", response.body
    assert_match "未確認", response.body
  end

  test "一覧：報告が0件のときは「まだ報告はありません」と表示される" do
    sign_in_as(@user)
    Sighting.where(user: @user).delete_all
    get sightings_url
    assert_response :success
    assert_match "まだ報告はありません", response.body
  end

  test "一覧：メニューの自分の報告一覧がリンクになり、開いているときは aria-current が付く" do
    sign_in_as(@user)
    get sightings_url
    assert_select "a.site-menu__link[href=?][aria-current=page]", sightings_path, text: "自分の報告一覧"
  end

  test "市の職員は報告フォームを開けず、トップに戻されてメッセージが出る" do
    sign_in_as(users(:city))
    get new_sighting_url
    assert_redirected_to root_path
    follow_redirect!
    assert_match "猫の報告は、住民・世話人のアカウントで利用できます", response.body
  end

  # ===== 報告の編集（#46） =====
  # sightings(:one) は users(:one)（住民）の未確認の報告。猫は cats(:one)、地区は areas(:one)

  test "編集：一覧で、未確認の報告にだけ「編集」リンクが出る" do
    confirmed = @user.sightings.create!(area: areas(:one), kind: "目撃", description: "確認済の報告", status: "確認済")
    sign_in_as(@user)
    get sightings_url

    assert_select "a[href=?]", edit_sighting_path(sightings(:one)), text: "編集"
    assert_select "a[href=?]", edit_sighting_path(confirmed), count: 0
  end

  test "編集：編集画面に、今の内容が入ったフォームが出る" do
    sign_in_as(@user)
    get edit_sighting_url(sightings(:one))

    assert_response :success
    assert_select "h1", "報告を編集する"
    assert_select "form[action=?]", sighting_path(sightings(:one)) do
      assert_select "select[name='sighting[cat_id]'] option[selected][value=?]", cats(:one).id.to_s
      assert_select "select[name='sighting[kind]'] option[selected]", text: "ふん尿"
      assert_select "textarea[name='sighting[description]']", text: /庭にふんがあった/
      assert_select "input[type=submit][value=?]", "更新する"
    end
  end

  test "編集：保存すると一覧に戻ってメッセージが出て、内容が変わる" do
    sighting = sightings(:one)
    sign_in_as(@user)
    patch sighting_url(sighting), params: { sighting: { cat_id: "", area_id: areas(:two).id, kind: "鳴き声", description: "夜中に鳴いていた" } }

    assert_redirected_to sightings_path
    sighting.reload
    assert_nil sighting.cat
    assert_equal areas(:two), sighting.area
    assert_equal "鳴き声", sighting.kind
    assert_equal "夜中に鳴いていた", sighting.description

    follow_redirect!
    assert_select ".flash--notice", "報告を更新しました"
    assert_match "夜中に鳴いていた", response.body
  end

  test "編集：猫を選ぶと、地区はその猫の地区になる" do
    sighting = sightings(:one)
    sign_in_as(@user)
    patch sighting_url(sighting), params: { sighting: { cat_id: cats(:two).id, area_id: areas(:one).id, kind: "目撃", description: "見かけた" } }

    assert_equal cats(:two), sighting.reload.cat
    assert_equal cats(:two).area, sighting.area
  end

  test "編集：空欄があると保存されず、入力を残してエラーを表示する" do
    sighting = sightings(:one)
    sign_in_as(@user)
    patch sighting_url(sighting), params: { sighting: { cat_id: "", area_id: areas(:one).id, kind: "", description: "" } }

    assert_response :unprocessable_entity
    assert_match "報告の種類を選んでください", response.body
    assert_match "報告内容を記入してください", response.body
    assert_equal "庭にふんがあった", sighting.reload.description
  end

  test "編集：対応状況を送っても変わらない" do
    sighting = sightings(:one)
    sign_in_as(@user)
    patch sighting_url(sighting), params: { sighting: { kind: "目撃", description: "見かけた", status: "対応済" } }

    assert_equal "未確認", sighting.reload.status
  end

  test "編集：確認済・対応済の報告は、URLを直接開いても編集できず、一覧に戻される" do
    %w[確認済 対応済].each do |status|
      sighting = @user.sightings.create!(area: areas(:one), kind: "目撃", description: "元の内容", status: status)
      sign_in_as(@user)

      get edit_sighting_url(sighting)
      assert_redirected_to sightings_path
      assert_equal "世話人が確認した報告は編集できません", flash[:alert]

      patch sighting_url(sighting), params: { sighting: { kind: "目撃", description: "書き換え" } }
      assert_redirected_to sightings_path
      assert_equal "元の内容", sighting.reload.description
    end
  end

  test "編集：他の人の報告は、URLを直接開いても編集できず404になる" do
    other = sightings(:two)
    sign_in_as(@user)

    get edit_sighting_url(other)
    assert_response :not_found

    patch sighting_url(other), params: { sighting: { kind: "目撃", description: "書き換え" } }
    assert_response :not_found
    assert_equal "見かけない猫がいた", other.reload.description
  end

  test "編集：市の職員は編集できず、未ログインならログイン画面に移動する" do
    sign_in_as(users(:city))
    get edit_sighting_url(sightings(:one))
    assert_redirected_to root_path

    sign_out
    get edit_sighting_url(sightings(:one))
    assert_redirected_to new_session_path
  end

  test "市の職員は報告を送れない" do
    sign_in_as(users(:city))
    assert_no_difference("Sighting.count") do
      post sightings_url, params: { sighting: { area_id: areas(:one).id, kind: "目撃", description: "見かけた" } }
    end
    assert_redirected_to root_path
  end

  # ===== 報告の写真（Issue #52） =====

  def photo_upload(file = "cat_landscape.jpg")
    fixture_file_upload(file, "image/jpeg")
  end

  def text_upload
    Rack::Test::UploadedFile.new(StringIO.new("これは画像ではありません"), "text/plain", original_filename: "not_image.txt")
  end

  # 編集のテストで送る、写真以外の入力（sightings(:one) の今の内容）
  def edit_params(extra = {})
    { cat_id: cats(:one).id, area_id: areas(:one).id, kind: "ふん尿", description: "庭にふんがあった" }.merge(extra)
  end

  test "写真：自分の報告一覧で、写真のある報告だけ報告内容の下に写真が出て、押すと大きい写真が開く" do
    sightings(:one).photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    @user.sightings.create!(area: areas(:one), kind: "目撃", description: "写真なしの報告")
    sign_in_as(@user)
    get sightings_url

    assert_select "td", text: /庭にふんがあった/ do
      assert_select "a.sighting-photo[target=_blank] img.sighting-photo__image"
    end
    assert_select "td", text: /写真なしの報告/ do
      assert_select ".sighting-photo", 0
    end
  end

  test "写真：自分の報告一覧は、報告が増えても写真の取得でSQLの回数が増えない（N+1にならない）" do
    sightings(:one).photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    sign_in_as(@user)
    count_queries = lambda do
      queries = 0
      counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get sightings_url }
      queries
    end
    count_queries.call # 1回目は準備の読み込みが入るので数えない

    before = count_queries.call
    2.times do |i|
      s = @user.sightings.create!(area: areas(:one), kind: "目撃", description: "写真付き#{i}")
      s.photo.attach(io: file_fixture("cat_portrait.jpg").open, filename: "cat_portrait.jpg")
    end
    after = count_queries.call

    assert_select ".sighting-photo", 3
    assert_equal before, after
  end

  test "写真：新規の報告フォームに、画像だけを選べる写真の欄と注意書きがあり、「写真を外す」は出ない" do
    sign_in_as(@user)
    get new_sighting_url

    assert_select "form[enctype='multipart/form-data']" do
      assert_select "label[for=sighting_photo]", "写真（任意）"
      assert_select "input[type=file][name='sighting[photo]'][accept=?]", "image/jpeg,image/png,image/webp"
      assert_select "input[type=file][name='sighting[photo]'][aria-describedby~='sighting-photo-location-hint']"
      assert_select "#sighting-photo-hint", "JPEG・PNG・WebPの画像を1枚、5MBまで"
      assert_select "#sighting-photo-caution", "人の顔や表札、車のナンバーが写らないようにしてください"
      assert_select "#sighting-photo-location-hint", "撮影場所の位置情報は消してから選んでください"
    end
    assert_select "input[name='sighting[remove_photo]']", count: 0
    assert_select ".sighting-photo-field__hint--warning", count: 0
  end

  test "写真：写真を選んで報告すると、写真付きで保存される" do
    sign_in_as(@user)
    assert_difference("Sighting.count", 1) do
      post sightings_url, params: { sighting: { area_id: areas(:one).id, kind: "庭荒らし", description: "花壇が掘られていた", photo: photo_upload } }
    end

    assert_redirected_to complete_sightings_url
    assert Sighting.order(:id).last.photo.attached?
  end

  test "写真：画像以外のファイルを選ぶと保存されず、500にならずにメッセージと案内が出る" do
    sign_in_as(@user)
    assert_no_difference([ "Sighting.count", "ActiveStorage::Blob.count" ]) do
      post sightings_url, params: { sighting: { area_id: areas(:one).id, kind: "目撃", description: "見かけた", photo: text_upload } }
    end

    assert_response :unprocessable_entity
    assert_match "写真はJPEG・PNG・WebPの画像を選んでください", response.body
    assert_select ".sighting-photo-field__hint--warning", "写真を選んでいた場合は、写真をもう一度選んでください"
  end

  test "写真：写真の無い報告に、編集で写真を追加できる" do
    sighting = sightings(:one)
    sign_in_as(@user)
    patch sighting_url(sighting), params: { sighting: edit_params(photo: photo_upload) }

    assert_redirected_to sightings_path
    assert sighting.reload.photo.attached?
  end

  test "写真：写真のある報告の編集画面に、今の写真と「写真を外す」が出る" do
    sighting = sightings(:one)
    sighting.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    sign_in_as(@user)
    get edit_sighting_url(sighting)

    assert_select "img.sighting-photo-field__current-image[alt=?]", "今の写真"
    assert_select "input[type=checkbox][name='sighting[remove_photo]'][value='1']"
    assert_select "label[for=sighting_remove_photo]", "写真を外す"
  end

  test "写真：新しい写真を選ぶと、今の写真と差し替わる" do
    sighting = sightings(:one)
    sighting.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    sign_in_as(@user)
    patch sighting_url(sighting), params: { sighting: edit_params(photo: photo_upload("cat_portrait.jpg")) }

    assert_redirected_to sightings_path
    assert_equal "cat_portrait.jpg", sighting.reload.photo.filename.to_s
  end

  test "写真：「写真を外す」で保存すると、写真が外れて保存先からも消える" do
    sighting = sightings(:one)
    sighting.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    blob = sighting.photo.blob
    sign_in_as(@user)

    patch sighting_url(sighting), params: { sighting: edit_params(remove_photo: "1") }

    assert_redirected_to sightings_path
    assert_not sighting.reload.photo.attached?
    assert_not ActiveStorage::Blob.exists?(blob.id), "保存先のファイル（blob）も消えている"
    assert_not blob.service.exist?(blob.key)
  end

  test "写真：「写真を外す」と新しい写真を両方選んだときは、新しい写真に差し替える" do
    sighting = sightings(:one)
    sighting.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    sign_in_as(@user)
    patch sighting_url(sighting), params: { sighting: edit_params(remove_photo: "1", photo: photo_upload("cat_portrait.jpg")) }

    assert_equal "cat_portrait.jpg", sighting.reload.photo.filename.to_s
  end

  test "写真：写真を選ばずに編集を保存しても、今の写真は消えない（空の値が送られても）" do
    sighting = sightings(:one)
    sighting.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    sign_in_as(@user)

    patch sighting_url(sighting), params: { sighting: edit_params(description: "内容だけ直した") }
    assert sighting.reload.photo.attached?

    patch sighting_url(sighting), params: { sighting: edit_params(photo: "") }
    assert sighting.reload.photo.attached?
  end

  test "写真：ほかの入力がエラーのときは「写真を外す」にしても外れず、今の写真もそのまま表示される" do
    sighting = sightings(:one)
    sighting.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    sign_in_as(@user)
    patch sighting_url(sighting), params: { sighting: edit_params(description: "", remove_photo: "1") }

    assert_response :unprocessable_entity
    assert sighting.reload.photo.attached?
    assert_select "img.sighting-photo-field__current-image"
    assert_select ".sighting-photo-field__hint--warning"
  end

  test "写真：編集で画像以外のファイルを選ぶと保存されず、今の写真は残り、今の写真として表示される" do
    sighting = sightings(:one)
    sighting.photo.attach(io: file_fixture("cat_landscape.jpg").open, filename: "cat_landscape.jpg")
    sign_in_as(@user)
    patch sighting_url(sighting), params: { sighting: edit_params(photo: text_upload) }

    assert_response :unprocessable_entity
    assert_match "写真はJPEG・PNG・WebPの画像を選んでください", response.body
    assert_equal "cat_landscape.jpg", sighting.reload.photo.filename.to_s
    assert_select "img.sighting-photo-field__current-image[src*=?]", "cat_landscape.jpg"
  end
end
