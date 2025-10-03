class VideosController < ApplicationController
  before_action :set_video, only: [:show, :edit, :update, :destroy]

  def index
    @videos = Video.includes(:video_file_attachment, :thumbnail_attachment)
                   .order(created_at: :desc)
  end

  def show
  # já temos @video do before_action
  # Video.where,
  @videos = Video.where.not(id: @video.id).order(created_at: :desc).limit(5)
end


  def new
    @video = Video.new
  end

  def create
    @video = Video.new(video_params)
    @video.status = 'pending'

    if @video.save
      # Retorna JSON para o JavaScript
      render json: { 
        status: 'success', 
        id: @video.id,
        message: 'Vídeo criado com sucesso! Agora você pode fazer o upload.',
        video_url: video_path(@video)
      }
    else
      # Retorna JSON com erros
      render json: { 
        status: 'error', 
        message: 'Erro ao criar vídeo.',
        errors: @video.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @video.update(video_params)
      redirect_to @video, notice: 'Vídeo atualizado com sucesso!'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @video.delete_with_cleanup
    redirect_to videos_path, notice: 'Vídeo e todos os arquivos associados removidos com sucesso!'
  end

  def status
    @video = Video.find(params[:id])
    
    # Atualiza status baseado no Active Storage
    if @video.video_file.attached? && @video.video_file.metadata['analyzed']
      @video.update_column(:status, 'ready')
      
      # Atualiza duração se disponível
      if @video.video_file.metadata['duration'] && @video.duration.blank?
        @video.update_column(:duration, @video.video_file.metadata['duration'].to_i)
      end
    end
    
    render json: {
      status: @video.status,
      progress: @video.processing_progress,
      duration: @video.video_duration,
      dimensions: @video.video_dimensions,
      is_processed: @video.is_processed?
    }
  end

  def cancel_upload
    @video.cancel_upload
    redirect_to videos_path, notice: 'Upload cancelado com sucesso! Todos os arquivos foram removidos.'
  end

  private

  def set_video
    @video = Video.find(params[:id])
  end

  def video_params
    params.require(:video).permit(:title, :description, :video_file, :thumbnail, :status)
  end
end
