# 開発用のサンプルデータ（何度実行しても重複しないよう find_or_create_by! を使う）

areas = %w[新家中町 西堤学園町 新庄].index_with do |name|
  Area.find_or_create_by!(name: name)
end

# photo は db/seeds/images/ にある写真（Wikimedia Commons の CC0 の写真。Issue #43）
cats = [
  { area: "新家中町",   name: "みけ",     features: "三毛・しっぽが短い",     sex: "メス", ear_cut: true,  photo: "mike.jpg" },
  { area: "新家中町",   name: "くろ",     features: "黒猫・首元に白い毛",     sex: "オス", ear_cut: false, photo: "kuro.jpg" },
  { area: "西堤学園町", name: "はちわれ", features: "白黒のハチワレ",         sex: "不明", ear_cut: false, photo: "hachiware.jpg" },
  { area: "新庄",       name: "きじ",     features: "キジトラ・左耳が小さい", sex: "オス", ear_cut: true,  photo: "kiji.jpg" }
]

cats.each do |attrs|
  cat = Cat.find_or_create_by!(name: attrs[:name], area: areas[attrs[:area]]) do |new_cat|
    new_cat.features = attrs[:features]
    new_cat.sex = attrs[:sex]
    new_cat.ear_cut = attrs[:ear_cut]
  end

  # 写真がまだ無い猫にだけ付ける（何度実行しても写真が増えたり、画面で付け替えた写真を上書きしたりしない）
  next if cat.photo.attached?

  File.open(Rails.root.join("db/seeds/images", attrs[:photo]), "rb") do |file|
    cat.photo.attach(io: file, filename: attrs[:photo])
  end
end

# ログイン確認用のテストユーザー（アカウントの種類ごとに1人ずつ。パスワードはすべて "password"）
#   中村さん：世話人（README の想定ユーザー）／森さん：市の職員（同）／田中さん：住民
#   世話人は担当地区が必須。市の職員は地区を持たない
users = {
  "nakamura@example.com" => { role: "世話人", area: "新家中町" },
  "mori@example.com" => { role: "市の職員", area: nil },
  "tanaka@example.com" => { role: "住民", area: "新家中町" }
}.to_h do |email, attrs|
  user = User.find_or_initialize_by(email_address: email)
  user.password = "password" if user.new_record?
  user.role = attrs[:role]
  user.area = areas[attrs[:area]]
  user.save!
  [ email, user ]
end

# 地区の報告一覧（世話人用）の確認用に、住民の田中さんからの報告を入れておく
tanaka = users["tanaka@example.com"]
[
  { area: "新家中町", kind: "ふん尿", description: "玄関前にふんがあった" },
  { area: "新家中町", kind: "鳴き声", description: "夜中に鳴き声が続いている" },
  { area: "西堤学園町", kind: "目撃", description: "白黒の猫を公園で見かけた" }
].each do |attrs|
  tanaka.sightings.find_or_create_by!(description: attrs[:description]) do |sighting|
    sighting.area = areas[attrs[:area]]
    sighting.kind = attrs[:kind]
  end
end

puts "地区: #{Area.count}件 / 猫: #{Cat.count}匹（写真付き #{Cat.joins(:photo_attachment).count}匹） / ユーザー: #{User.count}人 / 報告: #{Sighting.count}件"
