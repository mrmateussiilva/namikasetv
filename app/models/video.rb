class Video < ApplicationRecord
  # Active Storage para upload de vídeos
  has_one_attached :video_file
  has_one_attached :thumbnail
  has_many :video_variants, dependent: :destroy
  has_many :upload_chunks, dependent: :destroy

  # Callbacks
  after_create :set_processing_status
  after_update :update_processing_status

  # Validações
  validates :title, presence: true, length: { minimum: 3, maximum: 100 }
  validates :description, length: { maximum: 500 }
  validates :status, presence: true, inclusion: { in: %w[pending processing ready failed] }
  validates :duration, numericality: { greater_than: 0 }, allow_nil: true

  # Validações para arquivos (só valida se já tiver arquivo anexado)
  validate :video_file_format, if: -> { video_file.attached? }
  validate :video_file_size, if: -> { video_file.attached? }

  # Enums para status
  enum :status, {
    pending: 'pending',
    processing: 'processing', 
    ready: 'ready',
    failed: 'failed'
  }

  # Métodos para obter informações do vídeo
  def video_duration
    return duration if duration.present?
    return video_file.metadata['duration'].to_i if video_file.attached? && video_file.metadata['duration']
    nil
  end

  def video_dimensions
    return { width: video_file.metadata['width'], height: video_file.metadata['height'] } if video_file.attached? && video_file.metadata['width']
    nil
  end

  def processing_progress
    case status
    when 'pending'
      10
    when 'processing'
      50
    when 'ready'
      100
    when 'failed'
      0
    else
      0
    end
  end

  def is_processed?
    ready? && video_file.attached? && video_file.metadata['analyzed']
  end

  # Métodos para upload em chunks
  def upload_session_id
    "upload_#{id}_#{created_at.to_i}"
  end

  def chunks_uploaded
    upload_chunks.uploaded.count
  end

  def total_chunks
    upload_chunks.maximum(:total_chunks) || 0
  end

  def upload_progress
    return 0 if total_chunks.zero?
    (chunks_uploaded.to_f / total_chunks * 100).round(2)
  end

  def is_upload_complete?
    chunks_uploaded == total_chunks && total_chunks > 0
  end

  # Métodos para variantes
  def best_quality_variant
    video_variants.ready.ordered_by_quality.first
  end

  def available_resolutions
    video_variants.ready.pluck(:resolution).sort_by do |res|
      case res
      when '2160p' then 1
      when '1440p' then 2
      when '1080p' then 3
      when '720p' then 4
      when '480p' then 5
      when '360p' then 6
      when '240p' then 7
      else 8
      end
    end
  end

  def processing_progress
    if !is_upload_complete?
      upload_progress * 0.5 # Upload representa 50% do progresso
    elsif video_variants.ready.empty?
      50 + (video_variants.processing.count.to_f / 7 * 30) # Processamento representa 30%
    else
      100
    end
  end

  # Métodos para limpeza e exclusão
  def cleanup_upload_data
    # Remove todos os chunks de upload
    upload_chunks.destroy_all
    
    # Remove variantes de vídeo
    video_variants.each do |variant|
      variant.video_file.purge if variant.video_file.attached?
    end
    video_variants.destroy_all
    
    # Remove arquivos principais
    video_file.purge if video_file.attached?
    thumbnail.purge if thumbnail.attached?
    
    Rails.logger.info "Dados de upload limpos para vídeo #{id}"
  end

  def delete_with_cleanup
    cleanup_upload_data
    destroy
  end

  def cancel_upload
    cleanup_upload_data
    update_column(:status, 'failed')
  end

  private

  def set_processing_status
    self.update_column(:status, 'processing') if self.status == 'pending'
  end

  def update_processing_status
    # Verifica se o arquivo foi analisado pelo Active Storage
    if video_file.attached? && video_file.metadata['analyzed']
      # Atualiza duração se disponível
      if video_file.metadata['duration'] && self.duration.blank?
        self.update_column(:duration, video_file.metadata['duration'].to_i)
      end
      
      # Marca como pronto
      self.update_column(:status, 'ready')
    end
  end

  def video_file_format
    return unless video_file.attached?

    allowed_types = %w[video/mp4 video/avi video/mov video/wmv video/flv video/webm]
    unless allowed_types.include?(video_file.content_type)
      errors.add(:video_file, 'deve ser um arquivo de vídeo válido (MP4, AVI, MOV, WMV, FLV, WebM)')
    end
  end

  def video_file_size
    return unless video_file.attached?

    # Limite de 500MB
    max_size = 500.megabytes
    if video_file.byte_size > max_size
      errors.add(:video_file, "deve ter menos de #{max_size / 1.megabyte}MB")
    end
  end
end
