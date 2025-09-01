# frozen_string_literal: true

module TaskQueue
  class Worker
    attr_reader :queues, :running, :thread

    def initialize(queues: ['default'], poll_interval: 1)
      @queues = Array(queues)
      @poll_interval = poll_interval
      @running = false
      @thread = nil
    end

    # Start the worker
    def start
      return if @running

      @running = true
      @thread = Thread.new { work_loop }
      
      TaskQueue.logger.info("Worker started, processing queues: #{@queues.join(', ')}")
      self
    end

    # Stop the worker
    def stop
      return unless @running

      @running = false
      @thread&.join(5) # Wait up to 5 seconds for graceful shutdown
      
      TaskQueue.logger.info('Worker stopped')
    end

    # Check if worker is alive
    def alive?
      @thread&.alive? == true
    end

    private

    def work_loop
      while @running
        begin
          process_next_job || sleep(@poll_interval)
        rescue => e
          TaskQueue.logger.error("Worker error: #{e.message}")
          TaskQueue.logger.error(e.backtrace.join("\n"))
          sleep(@poll_interval)
        end
      end
    end

    def process_next_job
      job = Queue.dequeue(@queues)
      return false unless job

      execute_job(job)
      true
    rescue => e
      TaskQueue.logger.error("Failed to process job: #{e.message}")
      false
    end

    def execute_job(job)
      start_time = Time.now
      job.log_info("Started processing")

      begin
        job.perform
        duration = Time.now - start_time
        job.log_info("Completed in #{duration.round(3)}s")
        Queue.complete_job(job)
      rescue => e
        duration = Time.now - start_time
        job.log_error("Failed after #{duration.round(3)}s: #{e.message}")
        Queue.fail_job(job, e)
        raise e
      end
    end
  end
end