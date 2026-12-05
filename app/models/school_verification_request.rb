require "uri"

class SchoolVerificationRequest < ApplicationRecord
  TOKEN_PURPOSE = :school_verification

  belongs_to :user
  attr_readonly :user_id, :email, :expires_at

  normalizes :email, with: ->(email) { email.strip }
  validates :expires_at, presence: true
  validate :school_email_address

  scope :pending, -> { where(used_at: nil, replaced_at: nil) }

  def self.find_usable_for(member, token)
    verification_request = find_signed(token, purpose: TOKEN_PURPOSE)
    verification_request if verification_request&.usable_by?(member)
  end

  def school_name
    domain = email.to_s.split("@", 2).last&.downcase
    verification_options.approved_domains[domain]
  end

  def issue
    user.with_lock do
      requests = user.school_verification_requests
      now = Time.current
      recent = requests.where(created_at: (now - verification_options.request_window)..now)
      next false if recent.count >= verification_options.request_limit

      requests.pending.update_all(replaced_at: now)
      save!
    end
  end

  def confirmation_token
    signed_id(purpose: TOKEN_PURPOSE, expires_at: expires_at)
  end

  def usable_by?(member)
    user_id == member.id && used_at.nil? && replaced_at.nil? && expires_at.future? && school_name.present?
  end

  private

  def verification_options
    Rails.configuration.x.school_verification
  end

  def school_email_address
    if !valid_email_address?
      errors.add(:email, "must be a valid school email.")
    elsif school_name.blank?
      errors.add(:email, "must use an approved school domain.")
    end
  end

  def valid_email_address?
    address = email.to_s
    return false unless address.bytesize <= 254 && URI::MailTo::EMAIL_REGEXP.match?(address)

    local_part, = address.split("@", 2)
    local_part.bytesize <= 64 && /\A[^.]+(?:\.[^.]+)*\z/.match?(local_part)
  end
end
