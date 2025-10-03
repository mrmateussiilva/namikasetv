class CreateVideoVariants < ActiveRecord::Migration[8.0]
  def change
    create_table :video_variants do |t|
      t.references :video, null: false, foreign_key: true
      t.string :resolution
      t.integer :bitrate
      t.integer :file_size
      t.string :status

      t.timestamps
    end
    add_index :video_variants, :status
  end
end
