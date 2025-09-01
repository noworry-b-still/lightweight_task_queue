# frozen_string_literal: true

require 'redis'
require 'connection_pool'
require 'json'
require 'logger'
require 'securerandom'
require 'time'

require_relative 'task_queue/version'
require_relative 'task_queue/job'
require_relative 'task_queue/queue'
require_relative 'task_queue/worker'
require_relative 'task_queue/scheduler'
require_relative 'task_queue/monitor'

module TaskQueue
  class << self
    attr_accessor :redis_pool, :logger, :namespace

    def configure
      yield self if block_given?
    end

    def redis_pool
      @redis_pool ||= ConnectionPool.new(size: 10) { Redis.new }
    end

    def logger
      @logger ||= Logger.new($stdout).tap do |log|
        log.level = Logger::INFO
        log.formatter = proc do |severity, datetime, progname, msg|
          "[#{datetime}] #{severity}: #{msg}\n"
        end
      end
    end

    def namespace
      @namespace ||= 'task_queue'
    end
  end
end