# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TaskQueue::Queue do
  let(:job) { TestJob.new(message: 'test') }

  describe '.enqueue' do
    it 'enqueues job immediately' do
      TaskQueue::Queue.enqueue(job)
      
      stats = TaskQueue::Queue.stats('test')
      expect(stats[:pending]).to eq(1)
    end

    it 'schedules job for future' do
      future_time = Time.now + 3600
      job.schedule_at(future_time)
      
      TaskQueue::Queue.enqueue(job)
      
      stats = TaskQueue::Queue.stats('test')
      expect(stats[:pending]).to eq(0)
      expect(stats[:scheduled]).to eq(1)
    end
  end

  describe '.dequeue' do
    before { TaskQueue::Queue.enqueue(job) }

    it 'dequeues job from queue' do
      dequeued_job = TaskQueue::Queue.dequeue(['test'])
      
      expect(dequeued_job).to be_a(TestJob)
      expect(dequeued_job.id).to eq(job.id)
    end

    it 'returns nil when no jobs available' do
      TaskQueue::Queue.dequeue(['test']) # dequeue the job
      empty_result = TaskQueue::Queue.dequeue(['test'])
      
      expect(empty_result).to be_nil
    end
  end

  describe '.stats' do
    before do
      TaskQueue::Queue.enqueue(job)
      # Dequeue to move to processing
      TaskQueue::Queue.dequeue(['test'])
    end

    it 'returns queue statistics' do
      stats = TaskQueue::Queue.stats('test')
      
      expect(stats).to include(
        queue_name: 'test',
        pending: 0,
        processing: 1,
        failed: 0
      )
    end
  end

  describe '.complete_job' do
    before do
      TaskQueue::Queue.enqueue(job)
      @dequeued_job = TaskQueue::Queue.dequeue(['test'])
    end

    it 'removes job from processing queue' do
      TaskQueue::Queue.complete_job(@dequeued_job)
      
      stats = TaskQueue::Queue.stats('test')
      expect(stats[:processing]).to eq(0)
    end
  end

  describe '.fail_job' do
    before do
      TaskQueue::Queue.enqueue(job)
      @dequeued_job = TaskQueue::Queue.dequeue(['test'])
    end

    it 'handles job failure with retry' do
      error = StandardError.new('Test error')
      TaskQueue::Queue.fail_job(@dequeued_job, error)
      
      stats = TaskQueue::Queue.stats('test')
      expect(stats[:processing]).to eq(0)
      expect(stats[:scheduled]).to eq(1) # Job scheduled for retry
    end
  end
end