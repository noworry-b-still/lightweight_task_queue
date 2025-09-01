# Lightweight Task Queue

A simple, reliable task queue system built on Redis with retry logic, priority scheduling, and monitoring capabilities.

## Features

* ✅ **Lightweight**: Minimal dependencies, simple architecture
* ✅ **Reliable**: Uses Redis BRPOPLPUSH for reliable job processing
* ✅ **Retry Logic**: Automatic retries with exponential backoff
* ✅ **Priority Queues**: Process high-priority jobs first
* ✅ **Scheduled Jobs**: Schedule jobs for future execution
* ✅ **Monitoring**: Built-in statistics and health checks
* ✅ **Thread Safe**: Uses connection pooling for concurrent access
* ✅ **Well Tested**: Comprehensive test suite

## Installation

Add to your Gemfile:

```ruby
gem 'lightweight_task_queue'
```

Or install directly:

```bash
gem install lightweight_task_queue
```

## Quick Start

### 1. Configure TaskQueue

```ruby
require 'task_queue'

TaskQueue.configure do |config|
  config.redis_pool = ConnectionPool.new(size: 10) { Redis.new(url: 'redis://localhost:6379') }
  config.namespace = 'my_app'
  config.logger.level = Logger::INFO
end
```

### 2. Create Job Classes

```ruby
class EmailJob < TaskQueue::Job
  set_queue 'emails'
  set_priority 8
  set_max_retries 5

  def perform
    to = args[:to]
    subject = args[:subject]
    body = args[:body]
    
    # Send email logic here
    send_email(to, subject, body)
    
    log_info("Email sent to #{to}")
  end
end
```

### 3. Enqueue Jobs

```ruby
# Enqueue job immediately
EmailJob.new(
  to: 'user@example.com',
  subject: 'Welcome!',
  body: 'Welcome to our service!'
).enqueue

# Schedule job for later
EmailJob.new(
  to: 'user@example.com',
  subject: 'Reminder',
  body: 'Don\'t forget to...'
).schedule_in(3600).enqueue  # 1 hour from now

# Schedule for specific time
EmailJob.new(
  to: 'user@example.com',
  subject: 'Newsletter',
  body: 'This week in...'
).schedule_at(Time.parse('2025-09-01 09:00:00')).enqueue
```

### 4. Start Workers

```ruby
# Start a worker for specific queues
worker = TaskQueue::Worker.new(
  queues: ['emails', 'default'],
  poll_interval: 1
)
worker.start

# Start scheduler for scheduled jobs
scheduler = TaskQueue::Scheduler.new(poll_interval: 5)
scheduler.start

# Keep running (in production, you'd use a process manager)
trap('INT') do
  puts 'Shutting down...'
  worker.stop
  scheduler.stop
  exit
end

loop { sleep 1 }
```

---

## Configuration

```ruby
TaskQueue.configure do |config|
  # Redis connection pool
  config.redis_pool = ConnectionPool.new(size: 10) do
    Redis.new(
      url: ENV['REDIS_URL'] || 'redis://localhost:6379',
      timeout: 5,
      reconnect_attempts: 3
    )
  end
  
  # Namespace for Redis keys (default: 'task_queue')
  config.namespace = 'my_app_jobs'
  
  # Logger configuration
  config.logger = Logger.new($stdout)
  config.logger.level = Logger::INFO
end
```

---

## Job Classes

### Basic Job Structure

```ruby
class MyJob < TaskQueue::Job
  set_queue 'my_queue'
  set_priority 8
  set_max_retries 5

  def perform
    data = args[:data]
    process_data(data)
    log_info("Processed #{data.size} items")
  end

  private
  def process_data(data)
    # Implementation here
  end
end
```

### Job Arguments

```ruby
job = MyJob.new(
  user_id: 123,
  action: 'send_notification',
  options: { urgent: true }
)
```

Inside `perform`:

```ruby
def perform
  user_id = args[:user_id]
  action = args[:action]
  options = args[:options]
end
```

---

## Scheduling Jobs

```ruby
# Schedule in X seconds
job.schedule_in(3600)  # 1 hour

# Schedule at specific time
job.schedule_at(Time.parse('2025-12-25 09:00:00'))

# Chain methods
MyJob.new(data: 'test').schedule_in(60).enqueue
```

---

## Workers

### Basic Worker

```ruby
worker = TaskQueue::Worker.new(
  queues: ['high_priority', 'default', 'low_priority'],
  poll_interval: 1
)

worker.start
worker.stop
```

### Multiple Workers

```ruby
urgent_worker = TaskQueue::Worker.new(queues: ['urgent'])
general_worker = TaskQueue::Worker.new(
  queues: ['high', 'medium', 'low'],
  poll_interval: 0.5
)

[urgent_worker, general_worker].each(&:start)
```

---

## Scheduling

```ruby
scheduler = TaskQueue::Scheduler.new(poll_interval: 5)
scheduler.start
scheduler.stop
```

---

## Monitoring

### Queue Statistics

```ruby
stats = TaskQueue::Queue.stats('emails')
# => { queue_name: 'emails', pending: 12, processing: 3, failed: 1, scheduled: 5 }

all_stats = TaskQueue::Queue.stats
```

### System Monitoring

```ruby
stats = TaskQueue::Monitor.stats
healthy = TaskQueue::Monitor.health_check
sizes = TaskQueue::Monitor.queue_sizes
failed = TaskQueue::Monitor.failed_jobs('emails', limit: 10)
scheduled = TaskQueue::Monitor.scheduled_jobs(limit: 20)
```

---

## Retry Management

```ruby
TaskQueue::Queue.retry_failed_jobs('emails', 10)
TaskQueue::Queue.clear('emails')
```

---

## Priority System

```ruby
class UrgentJob < TaskQueue::Job
  set_queue 'urgent'
  set_priority 10
end

class NormalJob < TaskQueue::Job
  set_queue 'normal'
  set_priority 5
end

class CleanupJob < TaskQueue::Job
  set_queue 'cleanup'
  set_priority 1
end

worker = TaskQueue::Worker.new(queues: ['urgent', 'normal', 'cleanup'])
```

---

## Error Handling and Retries

Exponential backoff:

* 1st retry: 1 min
* 2nd retry: 5 min
* 3rd retry: 30 min
* Failed permanently → moved to failed queue

```ruby
class RetryableJob < TaskQueue::Job
  set_max_retries 5

  def perform
    call_external_api
  rescue Net::TimeoutError => e
    log_error("API timeout: #{e.message}")
    raise
  end
end
```

---

## Production Deployment

### systemd

```ini
[Unit]
Description=TaskQueue Worker
After=redis.service

[Service]
Type=simple
User=deploy
WorkingDirectory=/app
ExecStart=/usr/local/bin/ruby worker.rb
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
```

### Docker

```dockerfile
FROM ruby:3.2
WORKDIR /app
COPY Gemfile* ./
RUN bundle install
COPY . .
CMD ["ruby", "worker.rb"]
```

---

## Monitoring Script

```ruby
#!/usr/bin/env ruby
require_relative 'lib/task_queue'

TaskQueue.configure do |config|
  config.redis_pool = ConnectionPool.new(size: 5) { Redis.new }
end

loop do
  stats = TaskQueue::Monitor.stats
  puts "\n=== TaskQueue Stats ==="
  puts "Time: #{stats[:timestamp]}"

  stats[:queues].each do |queue_name, queue_stats|
    puts "#{queue_name}: pending=#{queue_stats[:pending]} processing=#{queue_stats[:processing]} failed=#{queue_stats[:failed]}"
  end

  sleep 10
end
```

---

## Performance Considerations

* Connection Pooling: tune pool size per concurrency
* Batch Processing: process multiple items per job
* Queue Separation: separate job types
* Monitoring: alerts for failed jobs and queue size
* Redis Memory: monitor usage for scheduled jobs

---

## Testing

```ruby
# spec/spec_helper.rb
require 'task_queue'

TaskQueue.configure do |config|
  config.redis_pool = ConnectionPool.new(size: 5) { Redis.new(db: 15) }
  config.namespace = 'test'
end

RSpec.describe MyJob do
  before { TaskQueue.redis_pool.with { |r| r.flushdb } }
  
  it 'processes job correctly' do
    job = MyJob.new(data: 'test')
    job.enqueue
    expect(TaskQueue::Queue.stats('default')[:pending]).to eq(1)
  end
end
```

---

## Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Write tests
4. Run tests (`bundle exec rspec`)
5. Commit (`git commit -am 'Add amazing feature'`)
6. Push (`git push origin feature/amazing-feature`)
7. Create PR

---

## License

MIT License - see LICENSE file for details.

---

This lightweight task queue system provides a robust foundation for background job processing with Redis. It implements reliable queue patterns with priority scheduling, retry logic, and monitoring. Designed to be production-ready with error handling, connection pooling, and tests. Extend with job batching, web UI, or Ruby framework integrations.
