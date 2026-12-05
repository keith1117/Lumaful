require "uri"

class NotificationPreference < ApplicationRecord
  CHANNEL_LABELS = { "in_app" => "In app", "email" => "Email", "sms" => "SMS" }.freeze
  BOOLEAN_VALUES = [ true, false, 1, 0, "1", "0", "true", "false" ].freeze
  PHONE_PATTERN = /\A\+[1-9]\d{7,14}\z/

  belongs_to :user

  normalizes :channels, with: ->(value) { value.is_a?(Array) ? value.reject { |channel| channel == "" }.uniq : value }
  normalizes :email_address, with: ->(value) { value.strip }
  normalizes :phone_number, with: ->(value) { value.strip }
  validate :valid_settings

  def self.for(user)
    user.notification_preference || new(user: user)
  end

  def delivery_email
    email_address || user.email
  end

  def delivery_phone
    phone_number || user.phone_number
  end

  def email_available?
    URI::MailTo::EMAIL_REGEXP.match?(delivery_email.to_s)
  end

  def sms_available?
    sms_consent? && PHONE_PATTERN.match?(delivery_phone.to_s)
  end

  def channel_available?(channel, reminder: false)
    return false if reminder && !reminders_enabled?
    return false unless channels.include?(channel)

    case channel
    when "email" then email_available?
    when "sms" then sms_available?
    when "in_app" then true
    end
  end

  private

  def valid_settings
    errors.add(:reminders_enabled, "is an invalid reminder setting.") unless BOOLEAN_VALUES.include?(reminders_enabled_before_type_cast)
    errors.add(:sms_consent, "is invalid.") unless BOOLEAN_VALUES.include?(sms_consent_before_type_cast)

    return errors.add(:channels, "choose at least one channel.") unless channels.is_a?(Array) && channels.any?
    return errors.add(:channels, "contains an unsupported channel.") if (channels - CHANNEL_LABELS.keys).any?

    validate_contacts
  end

  def validate_contacts
    if channels.include?("email") && !email_available?
      errors.add(:email_address, "must be a valid email address.")
    end
    return unless channels.include?("sms")

    errors.add(:phone_number, "must be a valid phone number.") unless PHONE_PATTERN.match?(delivery_phone.to_s)
    errors.add(:sms_consent, "is required.") unless sms_consent?
  end
end
