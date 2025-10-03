class VideoProcessingJob < ApplicationJob
  queue_as :default

  def perform(video)
    @video = video
    @video.update_column(:status, 'processing')
    
    begin
      # Processa o vídeo original
      process_video_variants
      generate_thumbnails
      
      @video.update_column(:status, 'ready')
      Rails.logger.info "Vídeo #{@video.id} processado com sucesso"
    rescue => e
      @video.update_column(:status, 'failed')
      Rails.logger.error "Erro ao processar vídeo #{@video.id}: #{e.message}"
      raise e
    end
  end

  private

  def process_video_variants
    return unless @video.video_file.attached?

    # Define as resoluções para processar
    resolutions = [
      { name: '240p', height: 240, bitrate: '500k' },
      { name: '360p', height: 360, bitrate: '800k' },
      { name: '480p', height: 480, bitrate: '1200k' },
      { name: '720p', height: 720, bitrate: '2500k' },
      { name: '1080p', height: 1080, bitrate: '5000k' }
    ]

    # Obtém informações do vídeo original
    original_height = @video.video_dimensions&.dig(:height) || 720
    
    resolutions.each do |res|
      # Só processa se a resolução for menor ou igual à original
      next if res[:height] > original_height
      
      variant = @video.video_variants.find_or_create_by(resolution: res[:name]) do |v|
        v.bitrate = res[:bitrate].to_i * 1000 # Converte para bps
        v.status = 'pending'
      end
      
      variant.update(status: 'processing')
      
      # Processa a variante
      process_variant(variant, res)
      
      variant.update(status: 'ready')
    end
  end

  def process_variant(variant, resolution_config)
    return unless @video.video_file.attached?

    begin
      # Cria arquivo temporário para a variante
      temp_output = Tempfile.new(['variant', '.mp4'])
      
      # Comando FFmpeg para processar a variante
      ffmpeg_command = [
        'ffmpeg',
        '-i', @video.video_file.blob.service.path_for(@video.video_file.key),
        '-vf', "scale=-2:#{resolution_config[:height]}",
        '-c:v', 'libx264',
        '-b:v', resolution_config[:bitrate],
        '-c:a', 'aac',
        '-b:a', '128k',
        '-preset', 'fast',
        '-crf', '23',
        '-movflags', '+faststart',
        '-y', # Sobrescreve arquivo de saída
        temp_output.path
      ]

      # Executa o comando FFmpeg
      result = system(*ffmpeg_command)
      
      if result && File.exist?(temp_output.path)
        # Anexa a variante processada
        variant.video_file.attach(
          io: File.open(temp_output.path),
          filename: "#{@video.id}_#{variant.resolution}.mp4",
          content_type: 'video/mp4'
        )
        
        # Atualiza informações do arquivo
        file_size = File.size(temp_output.path)
        variant.update(file_size: file_size)
        
        Rails.logger.info "Variante #{variant.resolution} processada com sucesso"
      else
        raise "FFmpeg falhou ao processar variante #{variant.resolution}"
      end
      
      temp_output.close
      temp_output.unlink
      
    rescue => e
      variant.update(status: 'failed')
      Rails.logger.error "Erro ao processar variante #{variant.resolution}: #{e.message}"
      raise e
    end
  end

  def generate_thumbnails
    return unless @video.video_file.attached?

    begin
      # Gera thumbnail do meio do vídeo
      temp_thumbnail = Tempfile.new(['thumbnail', '.jpg'])
      
      # Comando FFmpeg para gerar thumbnail
      ffmpeg_command = [
        'ffmpeg',
        '-i', @video.video_file.blob.service.path_for(@video.video_file.key),
        '-ss', '00:00:10', # Pega frame aos 10 segundos
        '-vframes', '1',
        '-vf', 'scale=640:-1',
        '-q:v', '2',
        '-y',
        temp_thumbnail.path
      ]

      result = system(*ffmpeg_command)
      
      if result && File.exist?(temp_thumbnail.path)
        @video.thumbnail.attach(
          io: File.open(temp_thumbnail.path),
          filename: "thumbnail_#{@video.id}.jpg",
          content_type: 'image/jpeg'
        )
        
        Rails.logger.info "Thumbnail gerado com sucesso para vídeo #{@video.id}"
      else
        Rails.logger.warn "Falha ao gerar thumbnail para vídeo #{@video.id}"
      end
      
      temp_thumbnail.close
      temp_thumbnail.unlink
      
    rescue => e
      Rails.logger.error "Erro ao gerar thumbnail: #{e.message}"
    end
  end
end
