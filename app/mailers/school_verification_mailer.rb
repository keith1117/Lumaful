class SchoolVerificationMailer < ApplicationMailer
  around_deliver :omit_message_from_debug_log

  def verification_link
    @verification_request = params.fetch(:verification_request)
    mail to: @verification_request.email, subject: "Verify your school email"
  end

  private

  def omit_message_from_debug_log(&deliver)
    if logger
      logger.silence(Logger::INFO, &deliver)
    else
      deliver.call
    end
  end
end
