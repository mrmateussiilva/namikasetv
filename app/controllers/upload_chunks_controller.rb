class UploadChunksController < ApplicationController
  include Rails.application.routes.url_helpers
  
  before_action :set_video
  before_action :set_upload_chunk, only: [:show]

  def create
    # Recebe um chunk de upload
    chunk_data = params[:file_data]
    chunk_number = params[:chunk_number].to_i
    total_chunks = params[:total_chunks].to_i
    session_id = params[:session_id]
    
    # Valida parâmetros
    if chunk_data.nil? || chunk_number.zero? || total_chunks.zero?
      return render json: { 
        status: 'error', 
        message: 'Parâmetros inválidos' 
      }, status: :unprocessable_entity
    end
    
    # Converte chunk para base64 para armazenamento
    chunk_base64 = Base64.encode64(chunk_data.read)
    
    # Cria ou atualiza o chunk
    upload_chunk = UploadChunk.find_or_create_by(
      upload_session_id: session_id,
      chunk_number: chunk_number
    ) do |chunk|
      chunk.video = @video
      chunk.total_chunks = total_chunks
      chunk.file_data = chunk_base64
      chunk.status = 'pending'
    end
    
    # Atualiza status
    upload_chunk.update(
      file_data: chunk_base64,
      status: 'uploaded'
    )
    
    render json: {
      status: 'success',
      chunk_number: chunk_number,
      total_chunks: total_chunks,
      progress: (chunk_number.to_f / total_chunks * 100).round(2)
    }
  end

  def show
    # Retorna informações sobre um chunk específico
    render json: {
      chunk_number: @upload_chunk.chunk_number,
      total_chunks: @upload_chunk.total_chunks,
      status: @upload_chunk.status,
      progress: @upload_chunk.progress_percentage
    }
  end

  def index
    # Inicia uma nova sessão de upload
    session_id = SecureRandom.uuid
    chunk_size = 5.megabytes # 5MB por chunk
    
    render json: {
      session_id: session_id,
      chunk_size: chunk_size,
      video_id: @video.id,
      upload_url: video_upload_chunks_path(@video)
    }
  end

  def progress
    # Retorna progresso geral do upload
    chunks = @video.upload_chunks
    uploaded_count = chunks.uploaded.count
    total_count = chunks.maximum(:total_chunks) || 0
    
    render json: {
      uploaded_chunks: uploaded_count,
      total_chunks: total_count,
      progress: total_count > 0 ? (uploaded_count.to_f / total_count * 100).round(2) : 0,
      is_complete: uploaded_count == total_count && total_count > 0
    }
  end

  def complete
    # Finaliza o upload e inicia o processamento
    if @video.is_upload_complete?
      # Reconstrói o arquivo original dos chunks
      if reconstruct_file_from_chunks
        @video.update_column(:status, 'processing')
        # Inicia processamento assíncrono
        VideoProcessingJob.perform_later(@video)
        
        render json: { 
          status: 'success', 
          message: 'Upload concluído! Processamento iniciado.',
          video_url: video_path(@video)
        }
      else
        render json: { 
          status: 'error', 
          message: 'Erro ao reconstruir arquivo.' 
        }, status: :unprocessable_entity
      end
    else
      render json: { 
        status: 'error', 
        message: 'Upload não está completo.' 
      }, status: :unprocessable_entity
    end
  end

  def destroy
    # Remove um chunk específico
    if @upload_chunk.destroy
      render json: { 
        status: 'success', 
        message: 'Chunk removido com sucesso.' 
      }
    else
      render json: { 
        status: 'error', 
        message: 'Erro ao remover chunk.' 
      }, status: :unprocessable_entity
    end
  end

  def destroy_all
    # Remove todos os chunks de uma sessão
    session_id = params[:session_id]
    deleted_count = @video.upload_chunks.for_session(session_id).count
    
    if @video.upload_chunks.for_session(session_id).destroy_all
      render json: { 
        status: 'success', 
        message: "#{deleted_count} chunks removidos com sucesso.",
        deleted_count: deleted_count
      }
    else
      render json: { 
        status: 'error', 
        message: 'Erro ao remover chunks.' 
      }, status: :unprocessable_entity
    end
  end

  private

  def set_video
    @video = Video.find(params[:video_id])
  end

  def set_upload_chunk
    @upload_chunk = UploadChunk.find(params[:id])
  end

  def upload_chunk_params
    params.permit(:chunk_number, :total_chunks, :file_data, :session_id)
  end

  def reconstruct_file_from_chunks
    begin
      chunks = @video.upload_chunks.uploaded.ordered
      return false if chunks.empty?

      # Cria arquivo temporário em modo binário
      temp_file = Tempfile.new(['video', '.mp4'], binmode: true)
      
      chunks.each do |chunk|
        # Decodifica os dados base64 do chunk
        file_data = Base64.decode64(chunk.file_data)
        temp_file.write(file_data)
      end
      
      temp_file.rewind
      
      # Anexa o arquivo ao vídeo usando Active Storage
      @video.video_file.attach(
        io: temp_file,
        filename: "video_#{@video.id}.mp4",
        content_type: 'video/mp4'
      )
      
      temp_file.close
      temp_file.unlink
      
      true
    rescue => e
      Rails.logger.error "Erro ao reconstruir arquivo: #{e.message}"
      Rails.logger.error e.backtrace.join("\n")
      
      # Limpa o arquivo temporário em caso de erro
      begin
        temp_file&.close
        temp_file&.unlink
      rescue => cleanup_error
        Rails.logger.error "Erro ao limpar arquivo temporário: #{cleanup_error.message}"
      end
      
      false
    end
  end
end
