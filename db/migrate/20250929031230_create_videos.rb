class CreateVideos < ActiveRecord::Migration[8.0]
  def change
    create_table :videos do |t|
      t.string :title
      t.text :description
      t.integer :duration
      t.string :status

      t.timestamps
    end
    add_index :videos, :status
  end
end
