# frozen_string_literal: true

require_relative 'lib/task_queue/version'

Gem::Specification.new do |spec|
  spec.name = 'lightweight_task_queue'
  spec.version = TaskQueue::VERSION
  spec.authors = ['Dinesh Pandikona']
  spec.email = ['neupersonalusage.com']

  spec.summary = 'Lightweight task queue system with Redis backend'
  spec.description = 'A simple, reliable task queue system built on Redis with retry logic, priority scheduling, and monitoring capabilities'
  spec.homepage = 'https://github.com/noworry-b-still/lightweight_task_queue'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.0.0'

  spec.files = Dir.chdir(__dir__) do
    `git ls-files -z`.split("\x0").reject do |f|
      (File.expand_path(f) == __FILE__) || f.start_with?(*%w[bin/ test/ spec/ features/ .git .circleci appveyor])
    end
  end

  spec.bindir = 'exe'
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ['lib']

  spec.add_dependency 'redis', '~> 5.0'
  spec.add_dependency 'connection_pool', '~> 2.4'
  spec.add_dependency 'json', '~> 2.6'
end