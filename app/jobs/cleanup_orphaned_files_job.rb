class CleanupOrphanedFilesJob < ApplicationJob
  queue_as :default

  def perform(video_id = nil)
    if video_id
      cleanup_video_files(video_id)
    else
      cleanup_all_orphaned_files
    end
  end

  private

  def cleanup_video_files(video_id)
    video = Video.find_by(id: video_id)
    return unless video

    Rails.logger.info "Iniciando limpeza de arquivos para vídeo #{video_id}"

    # Remove chunks de upload órfãos
    orphaned_chunks = video.upload_chunks.where('created_at < ?', 24.hours.ago)
    deleted_chunks = orphaned_chunks.count
    orphaned_chunks.destroy_all

    # Remove variantes de vídeo órfãs
    orphaned_variants = video.video_variants.where('created_at < ?', 24.hours.ago)
    orphaned_variants.each do |variant|
      variant.video_file.purge if variant.video_file.attached?
    end
    deleted_variants = orphaned_variants.count
    orphaned_variants.destroy_all

    Rails.logger.info "Limpeza concluída: #{deleted_chunks} chunks e #{deleted_variants} variantes removidos"
  end

  def cleanup_all_orphaned_files
    Rails.logger.info "Iniciando limpeza geral de arquivos órfãos"

    # Remove chunks órfãos antigos
    orphaned_chunks = UploadChunk.where('created_at < ?', 7.days.ago)
    deleted_chunks = orphaned_chunks.count
    orphaned_chunks.destroy_all

    # Remove variantes órfãs
    orphaned_variants = VideoVariant.where('created_at < ?', 7.days.ago)
    orphaned_variants.each do |variant|
      variant.video_file.purge if variant.video_file.attached?
    end
    deleted_variants = orphaned_variants.count
    orphaned_variants.destroy_all

    # Remove blobs órfãos do Active Storage
    orphaned_blobs = ActiveStorage::Blob.left_joins(:attachments)
                                      .where(active_storage_attachments: { id: nil })
                                      .where('active_storage_blobs.created_at < ?', 7.days.ago)
    
    deleted_blobs = 0
    orphaned_blobs.find_each do |blob|
      begin
        blob.purge
        deleted_blobs += 1
      rescue => e
        Rails.logger.error "Erro ao remover blob #{blob.id}: #{e.message}"
      end
    end

    Rails.logger.info "Limpeza geral concluída: #{deleted_chunks} chunks, #{deleted_variants} variantes e #{deleted_blobs} blobs removidos"
  end
end
