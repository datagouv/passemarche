# frozen_string_literal: true

# Use inline adapter so jobs (emails, API calls) execute immediately during Cucumber scenarios.
# Individual jobs are tested in isolation via their own specs.

class CucumberQueueAdapter < ActiveJob::QueueAdapters::InlineAdapter
  def scheduled_jobs
    @scheduled_jobs ||= []
  end

  def enqueue_at(job, timestamp)
    scheduled_jobs << [job, timestamp]
  end

  def perform_due_jobs
    due_jobs, later_jobs = scheduled_jobs.partition { |_job, timestamp| timestamp <= Time.current.to_f }
    @scheduled_jobs = later_jobs
    due_jobs.map(&:first).each { |job| ActiveJob::Base.execute(job.serialize) }
  end
end

World(ActiveSupport::Testing::TimeHelpers)

Before do
  ActiveJob::Base.queue_adapter = CucumberQueueAdapter.new
end

After do
  travel_back
end
