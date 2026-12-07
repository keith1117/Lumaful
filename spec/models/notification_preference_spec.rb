require "rails_helper"

RSpec.describe NotificationPreference, type: :model do
  let(:member) { User.create!(name: "UserA", email: "usera@example.test", phone_number: "+12125550101") }
  subject(:settings) { described_class.for(member) }

  it { is_expected.to belong_to(:user) }

  it "defaults to in app notices and reminders for a member without settings" do
    expect(settings).to have_attributes(channels: [ "in_app" ], reminders_enabled: true, sms_consent: false)
  end

  it "requires at least one supported delivery channel" do
    [ [], [ "push" ] ].each do |channels|
      settings.channels = channels
      expect(settings).not_to be_valid
      expect(settings.errors[:channels]).to be_present
    end
  end

  it "rejects invalid choices for reminders and SMS consent" do
    settings.assign_attributes(reminders_enabled: "sometimes", sms_consent: "maybe")

    expect(settings).not_to be_valid
    expect(settings.errors[:reminders_enabled]).to be_present
    expect(settings.errors[:sms_consent]).to be_present
  end

  it "requires a valid address when email is enabled" do
    settings.assign_attributes(channels: [ "email" ], email_address: "invalid")

    expect(settings).not_to be_valid
    expect(settings.errors[:email_address]).to be_present

    settings.email_address = nil
    expect(settings).to be_valid
    expect(settings.delivery_email).to eq(member.email)
  end

  it "requires a valid phone number and consent when SMS is enabled" do
    settings.assign_attributes(channels: [ "sms" ], phone_number: "invalid")

    expect(settings).not_to be_valid
    expect(settings.errors[:phone_number]).to be_present
    expect(settings.errors[:sms_consent]).to be_present

    settings.assign_attributes(phone_number: nil, sms_consent: true)
    expect(settings).to be_valid
    expect(settings.delivery_phone).to eq(member.phone_number)
  end

  it "keeps an enabled channel available for updates when reminders are off" do
    settings.reminders_enabled = false

    expect(settings.channel_available?("in_app")).to be(true)
    expect(settings.channel_available?("in_app", reminder: true)).to be(false)
  end
end
