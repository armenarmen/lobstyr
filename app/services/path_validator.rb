class PathValidator
  class PathDeniedError < StandardError; end

  def self.validate!(path)
    new(path).validate!
  end

  def initialize(path)
    @path = File.expand_path(path)
  end

  def validate!
    check_denied_paths!
    check_allowed_paths!
    @path
  end

  private

  def check_denied_paths!
    denied_paths.each do |denied|
      if @path.start_with?(denied.to_s)
        raise PathDeniedError, "Access denied: #{@path} is in a denied path"
      end
    end
  end

  def check_allowed_paths!
    return if allowed_paths.empty?

    unless allowed_paths.any? { |allowed| @path.start_with?(allowed.to_s) }
      raise PathDeniedError, "Access denied: #{@path} is not in an allowed path"
    end
  end

  def config
    Rails.application.config.lobstyr[:security] || {}
  end

  def allowed_paths
    (config[:allowed_paths] || []).map { |p| File.expand_path(p.to_s) }
  end

  def denied_paths
    (config[:denied_paths] || []).map { |p| File.expand_path(p.to_s) }
  end
end
