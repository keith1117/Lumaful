require "uri"

class SchoolVerificationRequest < ApplicationRecord
  TOKEN_PURPOSE = :school_verification

  belongs_to :user
  attr_readonly :user_id, :email, :expires_at

  normalizes :email, with: ->(email) { email.strip }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP, message: "must be a valid school email." }
  validates :expires_at, presence: true
  validate :approved_email_domain

  scope :pending, -> { where(used_at: nil, replaced_at: nil) }

  def self.find_usable_for(member, token)
    verification_request = find_signed(token, purpose: TOKEN_PURPOSE)
    verification_request if verification_request&.usable_by?(member)
  end

  def school_name
    domain = email.to_s.split("@", 2).last&.downcase
    Rails.configuration.x.school_verification.approved_domains[domain]
  end

  def confirmation_token
    signed_id(purpose: TOKEN_PURPOSE, expires_at: expires_at)
  end

  def usable_by?(member)
    user_id == member.id && used_at.nil? && replaced_at.nil? && expires_at.future? && school_name.present?
  end

  private

  def approved_email_domain
    errors.add(:email, "must use an approved school domain.") if errors[:email].empty? && school_name.blank?
  end
end
