class MemoryConsolidationJob < ApplicationJob
  queue_as :default

  ARCHIVE_AFTER = 90.days

  def perform
    Memory.where("last_accessed_at < ?", ARCHIVE_AFTER.ago).find_each do |memory|
      Rails.logger.info("[MemoryConsolidation] Archiving memory #{memory.id}: #{memory.key || memory.content.truncate(50)}")
      memory.destroy
    end
  end
end
