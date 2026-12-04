class AddAreaToUsers < ActiveRecord::Migration[8.1]
  def change
    # README のデータモデルどおり、ユーザーに担当・居住地区を持たせる
    # 市の職員は地区を持たないので空でもよい（世話人は User モデルで必須にする）
    add_reference :users, :area, null: true, foreign_key: true
  end
end
