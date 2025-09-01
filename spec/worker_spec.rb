# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TaskQueue::Worker do
  let(:worker) { TaskQueue::Worker.new(queues: ['test'], poll_interval: 0.1) }
  let(:callback) { double('callback') }

  describe '#start and #stop' do
    it 'starts and stops worker' do
      worker.start
      expect(worker.running).to be true
      expect(worker.alive?).to be true
      
      worker.stop
      expect(worker.running).to be false
    end
  end

  describe 'job processing' do
    before do
      allow(callback).to receive(:call)
    end

    it 'processes enqueued jobs' do
      job = TestJob.new(callback: callback)
      TaskQueue::Queue.enqueue(job)
      
      worker.start
      sleep(0.2) # Allow worker to process job
      worker.stop
      
      expect(callback).to have_received(:call)
      
      stats = TaskQueue::Queue.stats('test')
      expect(stats[:pending]).to eq(0)
      expect(stats[:processing]).to eq(0)
    end

    it 'handles job failures' do
      failing_job = Class.new(TaskQueue::Job) do
        set_queue 'test'
        
        def perform
          raise StandardError, 'Job failed'
        end
      end

      job = failing_job.new
      TaskQueue::Queue.enqueue(job)
      
      worker.start
      sleep(0.2)
      worker.stop
      
      stats = TaskQueue::Queue.stats('test')
      expect(stats[:pending]).to eq(0)
      expect(stats[:processing]).to eq(0)
      expect(stats[:scheduled]).to eq(1) # Job scheduled for retry
    end
  end
end