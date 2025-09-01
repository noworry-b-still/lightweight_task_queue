# frozen_string_literal: true

module TaskQueue
  class Queue
    PRIORITIES = (1..10).to_a.freeze

    class << self
      # Enqueue a job
      def enqueue(job)
        if job.scheduled_at && job.scheduled_at > Time.now
          schedule_job(job)
        else
          enqueue_now(job)
        end
      end

      # Get next job from queues based on priority
      def dequeue(queues = ['default'])
        with_redis do |redis|
          # Try each queue in priority order
          sorted_queues = get_sorted_queues(queues, redis)
          
          sorted_queues.each do |queue_name, _priority|
            job_data = redis.brpoplpush(
              queue_key(queue_name),
              processing_key(queue_name),
              timeout: 1
            )
            
            next unless job_data
            
            job = Job.from_json(job_data)
            job.log_info("Dequeued from #{queue_name}")
            return job
          end
          
          nil # No jobs available
        end
      end

      # Get queue statistics
      def stats(queue_name = nil)
        with_redis do |redis|
          if queue_name
            queue_stats(redis, queue_name)
          else
            all_queues_stats(redis)
          end
        end
      end

      # Clear a queue
      def clear(queue_name)
        with_redis do |redis|
          redis.del(queue_key(queue_name))
          redis.del(processing_key(queue_name))
          redis.del(failed_key(queue_name))
        end
      end

      # Retry failed jobs
      def retry_failed_jobs(queue_name, limit = 10)
        with_redis do |redis|
          failed_jobs = redis.lrange(failed_key(queue_name), 0, limit - 1)
          
          failed_jobs.each do |job_data|
            job = Job.from_json(job_data)
            if job.should_retry?
              job.increment_retry_count!
              job.schedule_in(job.next_retry_delay)
              schedule_job(job)
              redis.lrem(failed_key(queue_name), 1, job_data)
              job.log_info("Retrying job (attempt #{job.retry_count + 1})")
            end
          end
        end
      end

      # Mark job as completed
      def complete_job(job)
        with_redis do |redis|
          redis.lrem(processing_key(job.queue_name), 1, job.to_json)
          job.log_info('Job completed successfully')
        end
      end

      # Mark job as failed
      def fail_job(job, error)
        with_redis do |redis|
          redis.lrem(processing_key(job.queue_name), 1, job.to_json)
          
          if job.should_retry?
            job.increment_retry_count!
            retry_at = Time.now + job.next_retry_delay
            job.schedule_at(retry_at)
            schedule_job(job)
            job.log_info("Job failed, retrying at #{retry_at} (attempt #{job.retry_count + 1})")
          else
            redis.lpush(failed_key(job.queue_name), job.to_json)
            job.log_error("Job failed permanently: #{error.message}")
          end
        end
      end

      private

      def enqueue_now(job)
        with_redis do |redis|
          # Use priority-based queue
          redis.lpush(queue_key(job.queue_name), job.to_json)
          redis.zadd(priority_key, job.priority, job.queue_name)
          job.log_info("Enqueued to #{job.queue_name} with priority #{job.priority}")
        end
      end

      def schedule_job(job)
        with_redis do |redis|
          score = job.scheduled_at.to_f
          redis.zadd(scheduled_key, score, job.to_json)
          job.log_info("Scheduled for #{job.scheduled_at}")
        end
      end

      def get_sorted_queues(queue_names, redis)
        # Get queues sorted by priority (higher priority first)
        queue_priorities = {}
        
        queue_names.each do |queue_name|
          priority = redis.zscore(priority_key, queue_name) || 5
          queue_priorities[queue_name] = priority.to_i
        end
        
        queue_priorities.sort_by { |_name, priority| -priority }
      end

      def queue_stats(redis, queue_name)
        {
          queue_name: queue_name,
          pending: redis.llen(queue_key(queue_name)),
          processing: redis.llen(processing_key(queue_name)),
          failed: redis.llen(failed_key(queue_name)),
          scheduled: redis.zcount(scheduled_key, '-inf', '+inf')
        }
      end

      def all_queues_stats(redis)
        queue_names = redis.smembers(queues_key)
        stats = {}
        
        queue_names.each do |queue_name|
          stats[queue_name] = queue_stats(redis, queue_name)
        end
        
        stats
      end

      def with_redis(&block)
        TaskQueue.redis_pool.with(&block)
      end

      # Redis key helpers
      def queue_key(queue_name)
        "#{TaskQueue.namespace}:queue:#{queue_name}"
      end

      def processing_key(queue_name)
        "#{TaskQueue.namespace}:processing:#{queue_name}"
      end

      def failed_key(queue_name)
        "#{TaskQueue.namespace}:failed:#{queue_name}"
      end

      def scheduled_key
        "#{TaskQueue.namespace}:scheduled"
      end

      def priority_key
        "#{TaskQueue.namespace}:priorities"
      end

      def queues_key
        "#{TaskQueue.namespace}:queues"
      end
    end
  end
ends