# frozen_string_literal: true

require_relative '../lib/task_queue'
require_relative 'email_job'

# Configure TaskQueue
TaskQueue.configure do |config|
  config.redis_pool = ConnectionPool.new(size: 10) { Redis.new }
  config.logger.level = Logger::INFO
end

# Schedule jobs for different times
puts "Scheduling jobs..."

# Schedule email to be sent in 30 seconds
EmailJob.new(
  to: 'user1@example.com',
  subject: 'Scheduled Email',
  body: 'This email was scheduled to be sent'
).schedule_in(30).enqueue

# Schedule email to be sent at specific time
EmailJob.new(
  to: 'user2@example.com',
  subject: 'Future Email',
  body: 'This email will be sent in the future'
).schedule_at(Time.now + 120).enqueue # 2 minutes from now

puts "Jobs scheduled. Start scheduler and worker to process them."
puts "Scheduler will move jobs from scheduled set to queues when ready"

# Example of starting scheduler and worker
scheduler = TaskQueue::Scheduler.new(poll_interval: 5)
worker = TaskQueue::Worker.new(queues: ['emails'])

scheduler.start
worker.start

# Let them run for a while
puts "Running for 3 minutes..."
sleep(180)

scheduler.stop
worker.stop

puts "Stopped scheduler and worker"