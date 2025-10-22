class CreateTenants < ActiveRecord::Migration[7.0]
  def change
    create_table :tenants do |t|
      t.string :schema_name, null: false
      t.string :name, null: false
      t.string :subdomain
      t.jsonb :settings, default: {}
      t.datetime :discarded_at

      t.timestamps
    end

    add_index :tenants, :schema_name, unique: true
    add_index :tenants, :subdomain, unique: true, where: "subdomain IS NOT NULL"
    add_index :tenants, :discarded_at
  end
end
