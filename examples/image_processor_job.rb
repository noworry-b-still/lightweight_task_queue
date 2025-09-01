# frozen_string_literal: true

require_relative '../lib/task_queue'

class ImageProcessorJob < TaskQueue::Job
  set_queue 'images'
  set_priority 6
  set_max_retries 3

  def perform
    image_path = args[:image_path]
    transformations = args[:transformations] || []

    log_info("Processing image: #{image_path}")
    
    transformations.each do |transformation|
      apply_transformation(transformation)
    end
    
    log_info("Image processing completed")
  end

  private

  def apply_transformation(transformation)
    case transformation[:type]
    when 'resize'
      log_info("Resizing to #{transformation[:width]}x#{transformation[:height]}")
      sleep(0.3) # Simulate resize time
    when 'crop'
      log_info("Cropping to #{transformation[:x]},#{transformation[:y]} #{transformation[:width]}x#{transformation[:height]}")
      sleep(0.2) # Simulate crop time
    when 'filter'
      log_info("Applying #{transformation[:filter]} filter")
      sleep(0.4) # Simulate filter time
    else
      log_info("Unknown transformation: #{transformation[:type]}")
    end
  end
end

# Usage example
if __FILE__ == $0
  TaskQueue.configure do |config|
    config.redis_pool = ConnectionPool.new(size: 5) { Redis.new }
  end

  # Enqueue image processing job
  ImageProcessorJob.new(
    image_path: '/uploads/photo.jpg',
    transformations: [
      { type: 'resize', width: 800, height: 600 },
      { type: 'filter', filter: 'sepia' },
      { type: 'crop', x: 10, y: 10, width: 400, height: 300 }
    ]
  ).enqueue

  puts "Enqueued image processing job"
end