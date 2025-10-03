class UploadChunk < ApplicationRecord
  belongs_to :video
  
  # Validações
  validates :upload_session_id, presence: true
  validates :chunk_number, presence: true, numericality: { greater_than: 0 }
  validates :total_chunks, presence: true, numericality: { greater_than: 0 }
  validates :file_data, presence: true

  # Enums
  enum :status, {
    pending: 'pending',
    uploaded: 'uploaded',
    processing: 'processing',
    completed: 'completed',
    failed: 'failed'
  }

  # Scopes
  scope :for_session, ->(session_id) { where(upload_session_id: session_id) }
  scope :ordered, -> { order(:chunk_number) }

  # Métodos
  def is_last_chunk?
    chunk_number == total_chunks
  end

  def progress_percentage
    (chunk_number.to_f / total_chunks * 100).round(2)
  end
end
