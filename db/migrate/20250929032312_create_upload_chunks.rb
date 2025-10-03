class CreateUploadChunks < ActiveRecord::Migration[8.0]
  def change
    create_table :upload_chunks do |t|
      t.string :upload_session_id
      t.integer :chunk_number
      t.integer :total_chunks
      t.text :file_data
      t.string :status

      t.timestamps
    end
    add_index :upload_chunks, :status
  end
end
