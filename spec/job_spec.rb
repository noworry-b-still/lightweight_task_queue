# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TaskQueue::Job do
  let(:job) { TestJob.new(test_data: 'hello') }

  describe '#initialize' do
    it 'sets default attributes' do
      expect(job.id).to be_a(String)
      expect(job.queue_name).to eq('test')
      expect(job.args).to eq(test_data: 'hello')
      expect(job.priority).to eq(5)
      expect(job.retry_count).to eq(0)
      expect(job.created_at).to be_a(Time)
    end
  end

  describe '#schedule_at' do
    it 'sets scheduled_at time' do
      future_time = Time.now + 3600
      job.schedule_at(future_time)
      expect(job.scheduled_at).to eq(future_time)
    end
  end

  describe '#schedule_in' do
    it 'schedules job for future execution' do
      Timecop.freeze do
        job.schedule_in(1800) # 30 minutes
        expect(job.scheduled_at).to eq(Time.now + 1800)
      end
    end
  end

  describe '#to_json and .from_json' do
    it 'serializes and deserializes correctly' do
      json_data = job.to_json
      restored_job = TaskQueue::Job.from_json(json_data)
      
      expect(restored_job.id).to eq(job.id)
      expect(restored_job.queue_name).to eq(job.queue_name)
      expect(restored_job.args).to eq(job.args)
      expect(restored_job.priority).to eq(job.priority)
    end
  end

  describe 'retry logic' do
    it 'implements retry logic correctly' do
      expect(job.should_retry?).to be true
      expect(job.next_retry_delay).to eq(60)
      
      job.increment_retry_count!
      expect(job.retry_count).to eq(1)
      expect(job.next_retry_delay).to eq(300)
    end
  end
end