class TextBlastDeliveryJob < ApplicationJob
  self.log_arguments = false

  def perform(event_id, recipient_id, _message)
    logger.info { "Processed text blast queue preview for event #{event_id}, recipient #{recipient_id}." }
  end
end
