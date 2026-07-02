class CreateUsers < ActiveRecord::Migration[6.1]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :password_salt, null: false
      t.string :password_hash, null: false
      t.string :full_name, null: false
      t.string :phone
      t.string :address
      t.string :city
      t.string :state
      t.string :country
      t.string :postal_code
      t.text :bio

      t.timestamps
    end

    add_index :users, :email, unique: true
  end
end
