module VideosHelper
  def status_icon(status)
    case status
    when 'pending'
      '⏳'
    when 'processing'
      '⚙️'
    when 'ready'
      '✅'
    when 'failed'
      '❌'
    else
      '❓'
    end
  end

  def format_duration(seconds)
    return "0s" if seconds.nil? || seconds.zero?
    
    hours = seconds / 3600
    minutes = (seconds % 3600) / 60
    remaining_seconds = seconds % 60

    if hours > 0
      "#{hours}h #{minutes}m #{remaining_seconds}s"
    elsif minutes > 0
      "#{minutes}m #{remaining_seconds}s"
    else
      "#{remaining_seconds}s"
    end
  end
end
