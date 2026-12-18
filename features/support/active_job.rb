# frozen_string_literal: true

Before do
  ActiveJob::Base.queue_adapter = :test
  ActiveJob::Base.queue_adapter.perform_enqueued_jobs = true
end

After do
  travel_back
end
