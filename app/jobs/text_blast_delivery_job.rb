class TextBlastDeliveryJob < ApplicationJob
  self.log_arguments = false

  def perform(event_id, recipient_id, _message)
    # This worker is the queue preview. SMS transport is a separate integration.
    logger.info { "Processed text blast queue preview for event #{event_id}, recipient #{recipient_id}." }
  end
end
