class AddUserToCats < ActiveRecord::Migration[8.1]
  def change
    # README のデータモデルどおり、猫に「登録した世話人」を持たせる
    # すでに seeds で入っている猫は登録者が分からないので空でもよい（画面から登録する猫には必ず入る）
    add_reference :cats, :user, null: true, foreign_key: true
  end
end
