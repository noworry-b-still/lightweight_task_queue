# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TaskQueue::Scheduler do
  let(:scheduler) { TaskQueue::Scheduler.new(poll_interval: 0.1) }

  describe '#start and #stop' do
    it 'starts and stops scheduler' do
      scheduler.start
      expect(scheduler.running).to be true
      expect(scheduler.alive?).to be true
      
      scheduler.stop
      expect(scheduler.running).to be false
    end
  end

  describe 'scheduled job processing' do
    it 'moves scheduled jobs to queue when ready' do
      Timecop.freeze do
        # Schedule job for 1 second in the future
        job = TestJob.new(message: 'scheduled')
        job.schedule_in(1)
        TaskQueue::Queue.enqueue(job)
        
        # Verify job is scheduled
        stats = TaskQueue::Queue.stats('test')
        expect(stats[:pending]).to eq(0)
        expect(stats[:scheduled]).to eq(1)
        
        # Move time forward and start scheduler
        Timecop.travel(Time.now + 2)
        scheduler.start
        sleep(0.2) # Allow scheduler to process
        scheduler.stop
        
        # Verify job moved to queue
        stats = TaskQueue::Queue.stats('test')
        expect(stats[:pending]).to eq(1)
        expect(stats[:scheduled]).to eq(0)
      end
    end
  end
end