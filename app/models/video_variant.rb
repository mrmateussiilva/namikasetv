class VideoVariant < ApplicationRecord
  belongs_to :video
  has_one_attached :video_file

  # Validações
  validates :resolution, presence: true, inclusion: { in: %w[240p 360p 480p 720p 1080p 1440p 2160p] }
  validates :bitrate, presence: true, numericality: { greater_than: 0 }
  validates :status, presence: true

  # Enums
  enum :status, {
    pending: 'pending',
    processing: 'processing',
    ready: 'ready',
    failed: 'failed'
  }

  # Scopes
  scope :ready, -> { where(status: 'ready') }
  scope :by_resolution, ->(res) { where(resolution: res) }
  scope :ordered_by_quality, -> { order(Arel.sql("CASE resolution WHEN '2160p' THEN 1 WHEN '1440p' THEN 2 WHEN '1080p' THEN 3 WHEN '720p' THEN 4 WHEN '480p' THEN 5 WHEN '360p' THEN 6 WHEN '240p' THEN 7 END")) }

  # Métodos
  def resolution_height
    case resolution
    when '240p' then 240
    when '360p' then 360
    when '480p' then 480
    when '720p' then 720
    when '1080p' then 1080
    when '1440p' then 1440
    when '2160p' then 2160
    else 0
    end
  end

  def is_high_quality?
    ['720p', '1080p', '1440p', '2160p'].include?(resolution)
  end
end
