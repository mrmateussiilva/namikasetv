class AddVideoIdToUploadChunks < ActiveRecord::Migration[8.0]
  def change
    add_reference :upload_chunks, :video, null: false, foreign_key: true
  end
end
