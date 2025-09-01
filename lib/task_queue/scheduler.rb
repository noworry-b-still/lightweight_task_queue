# frozen_string_literal: true

module TaskQueue
  class Scheduler
    attr_reader :running, :thread

    def initialize(poll_interval: 5)
      @poll_interval = poll_interval
      @running = false
      @thread = nil
    end

    # Start the scheduler
    def start
      return if @running

      @running = true
      @thread = Thread.new { schedule_loop }
      
      TaskQueue.logger.info('Scheduler started')
      self
    end

    # Stop the scheduler
    def stop
      return unless @running

      @running = false
      @thread&.join(5)
      
      TaskQueue.logger.info('Scheduler stopped')
    end

    # Check if scheduler is alive
    def alive?
      @thread&.alive? == true
    end

    private

    def schedule_loop
      while @running
        begin
          process_scheduled_jobs
          sleep(@poll_interval)
        rescue => e
          TaskQueue.logger.error("Scheduler error: #{e.message}")
          sleep(@poll_interval)
        end
      end
    end

    def process_scheduled_jobs
      current_time = Time.now.to_f
      
      TaskQueue.redis_pool.with do |redis|
        # Get jobs that are ready to run
        ready_jobs = redis.zrangebyscore(
          "#{TaskQueue.namespace}:scheduled",
          '-inf',
          current_time,
          limit: [0, 100]
        )

        ready_jobs.each do |job_data|
          job = Job.from_json(job_data)
          
          # Remove from scheduled set and enqueue
          redis.zrem("#{TaskQueue.namespace}:scheduled", job_data)
          Queue.enqueue(job)
          
          job.log_info('Moved from scheduled to queue')
        end

        TaskQueue.logger.debug("Processed #{ready_jobs.size} scheduled jobs") if ready_jobs.any?
      end
    end
  end
end