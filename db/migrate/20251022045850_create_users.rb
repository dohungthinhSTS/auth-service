class CreateUsers < ActiveRecord::Migration[7.0]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :password_digest  # Can be null if using encrypted_password
      t.string :first_name
      t.string :last_name
      t.datetime :discarded_at
      t.datetime :last_sign_in_at
      t.integer :sign_in_count, default: 0
      t.string :current_sign_in_ip
      t.string :last_sign_in_ip

      t.timestamps
    end

    add_index :users, :email, unique: true
    add_index :users, :discarded_at
  end
end
