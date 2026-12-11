class CreateCareLogs < ActiveRecord::Migration[8.1]
  def change
    # README のデータモデル（CARE_LOG）どおり、猫ごとの世話の記録を残す
    create_table :care_logs do |t|
      t.references :cat, null: false, foreign_key: true
      # 記録した世話人。アカウントを消しても記録は残すので空でもよい（猫の登録者と同じ考え方）
      t.references :user, null: true, foreign_key: true
      t.string :kind, null: false
      t.date :done_on, null: false
      t.text :note

      t.timestamps
    end
  end
end
