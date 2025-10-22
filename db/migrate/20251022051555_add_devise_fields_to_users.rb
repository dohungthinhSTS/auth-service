class AddDeviseFieldsToUsers < ActiveRecord::Migration[7.0]
  def change
    # Devise password field (for backward compatibility with old DB)
    add_column :users, :encrypted_password, :string, default: "", null: false

    # Token fields for password reset and confirmation
    add_column :users, :confirmation_token, :string
    add_column :users, :reset_password_token, :string
    add_column :users, :reset_password_sent_at, :datetime
    add_column :users, :confirmed_at, :datetime

    # Active status
    add_column :users, :is_active, :boolean, default: true

    # Additional tracking fields from old system
    add_column :users, :provider, :string, default: "email"
    add_column :users, :uid, :string

    # Add indexes for token lookups
    add_index :users, :confirmation_token, unique: true
    add_index :users, :reset_password_token, unique: true
    add_index :users, [:uid, :provider], unique: true
  end
end
