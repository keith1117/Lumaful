require "active_job/queue_adapters/test_adapter"

Before("@activity_stream") do
  @dashboard_previous_queue = ActiveJob::Base.queue_adapter
  ActiveJob::Base.queue_adapter = :test
end

After("@activity_stream") do
  ActiveJob::Base.queue_adapter = @dashboard_previous_queue
end
