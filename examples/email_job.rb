# frozen_string_literal: true

require_relative '../lib/task_queue'

class EmailJob < TaskQueue::Job
  set_queue 'emails'
  set_priority 8
  set_max_retries 5

  def perform
    to = args[:to]
    subject = args[:subject]
    body = args[:body]

    log_info("Sending email to #{to}")
    
    # Simulate email sending
    if rand < 0.1 # 10% failure rate for demo
      raise StandardError, 'SMTP server unavailable'
    end
    
    # Simulate processing time
    sleep(0.5)
    
    log_info("Email sent successfully to #{to}")
  end
end

# Usage example
if __FILE__ == $0
  TaskQueue.configure do |config|
    config.redis_pool = ConnectionPool.new(size: 5) { Redis.new }
    config.logger.level = Logger::INFO
  end

  # Enqueue some email jobs
  5.times do |i|
    EmailJob.new(
      to: "user#{i}@example.com",
      subject: "Test Email #{i}",
      body: "This is test email number #{i}"
    ).enqueue
  end

  puts "Enqueued 5 email jobs. Start a worker to process them."
end