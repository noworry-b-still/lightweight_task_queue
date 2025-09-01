# frozen_string_literal: true

require 'rspec'
require 'timecop'
require 'simplecov'

SimpleCov.start

require_relative '../lib/task_queue'

RSpec.configure do |config|
  config.before(:suite) do
    # Use test Redis database
    TaskQueue.configure do |c|
      c.redis_pool = ConnectionPool.new(size: 5) { Redis.new(db: 15) }
      c.namespace = 'test_task_queue'
      c.logger.level = Logger::WARN
    end
  end

  config.before(:each) do
    # Clear Redis before each test
    TaskQueue.redis_pool.with { |redis| redis.flushdb }
  end

  config.after(:each) do
    Timecop.return
  end
end

# Test job class
class TestJob < TaskQueue::Job
  set_queue 'test'
  set_priority 5

  def perform
    # Test implementation
    args[:callback]&.call if args[:callback]
  end
end