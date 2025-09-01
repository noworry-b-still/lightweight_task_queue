# frozen_string_literal: true

module TaskQueue
  # Base job class that all jobs should inherit from
  class Job
    attr_reader :id, :queue_name, :args, :priority, :retry_count, :max_retries, :scheduled_at, :created_at

    MAX_RETRIES = 3
    RETRY_DELAYS = [60, 300, 1800].freeze # 1 minute, 5 minutes, 30 minutes

    def initialize(args = {})
      @id = SecureRandom.uuid
      @queue_name = self.class.queue_name
      @args = args
      @priority = self.class.priority
      @retry_count = 0
      @max_retries = self.class.max_retries
      @created_at = Time.now
      @scheduled_at = nil
    end

    # Override this method in subclasses
    def perform
      raise NotImplementedError, 'Subclasses must implement #perform'
    end

    # Schedule job to run at a specific time
    def schedule_at(time)
      @scheduled_at = time
      self
    end

    # Schedule job to run after a delay
    def schedule_in(seconds)
      schedule_at(Time.now + seconds)
    end

    # Enqueue the job
    def enqueue
      Queue.enqueue(self)
    end

    # Convert job to JSON for storage
    def to_json(*args)
      {
        id: @id,
        class: self.class.name,
        queue_name: @queue_name,
        args: @args,
        priority: @priority,
        retry_count: @retry_count,
        max_retries: @max_retries,
        scheduled_at: @scheduled_at&.iso8601,
        created_at: @created_at.iso8601
      }.to_json(*args)
    end

    # Create job from JSON
    def self.from_json(json_data)
      data = JSON.parse(json_data, symbolize_names: true)
      job_class = Object.const_get(data[:class])
      job = job_class.new(data[:args])
      
      job.instance_variable_set(:@id, data[:id])
      job.instance_variable_set(:@retry_count, data[:retry_count])
      job.instance_variable_set(:@scheduled_at, data[:scheduled_at] ? Time.parse(data[:scheduled_at]) : nil)
      job.instance_variable_set(:@created_at, Time.parse(data[:created_at]))
      
      job
    end

    # Job configuration class methods
    def self.queue_name
      @queue_name ||= 'default'
    end

    def self.set_queue(name)
      @queue_name = name.to_s
    end

    def self.priority
      @priority ||= 5
    end

    def self.set_priority(priority)
      @priority = priority.to_i
    end

    def self.max_retries
      @max_retries ||= MAX_RETRIES
    end

    def self.set_max_retries(retries)
      @max_retries = retries.to_i
    end

    # Retry logic
    def should_retry?
      @retry_count < @max_retries
    end

    def next_retry_delay
      RETRY_DELAYS[@retry_count] || RETRY_DELAYS.last
    end

    def increment_retry_count!
      @retry_count += 1
    end

    # Logging helpers
    def log_info(message)
      TaskQueue.logger.info("[Job #{@id}] #{message}")
    end

    def log_error(message)
      TaskQueue.logger.error("[Job #{@id}] #{message}")
    end
  end
end