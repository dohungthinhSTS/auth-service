class CreatePermissions < ActiveRecord::Migration[7.0]
  def change
    create_table :permissions do |t|
      t.string :subject, null: false
      t.string :action, null: false
      t.text :description
      t.string :service_name, default: 'auth'

      t.timestamps
    end

    add_index :permissions, [:subject, :action], unique: true
    add_index :permissions, :service_name
  end
end
