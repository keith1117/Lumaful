require "rails_helper"

RSpec.describe "BuddyRequest", type: :model do
  let(:host) { User.create!(name: "Event Host", email: "host@example.test") }
  let(:event) do
    Event.create!(user: host, title: "Robotics Hackathon", starts_at: 3.days.from_now,
                  visibility: Event::PUBLIC_VISIBILITY)
  end
  let(:jacob) { User.create!(name: "Jacob Elordi", email: "jacob@example.test") }
  let(:priya) { User.create!(name: "Priya Shah", email: "priya@example.test") }

  def join_matching(user, open_to_buddies: true)
    EventRsvp.create!(event: event, user: user, status: EventRsvp::GOING, open_to_buddies: open_to_buddies)
  end

  def build_request(sender: jacob, receiver: priya)
    BuddyRequest.new(event: event, sender: sender, receiver: receiver)
  end

  context "when both people are in buddy matching" do
    before do
      join_matching(jacob)
      join_matching(priya)
    end

    it "saves a request that starts out pending" do
      request = build_request
      request.save!

      expect(request.reload).to have_attributes(event: event, sender: jacob, receiver: priya)
      expect(request).to be_pending
    end

    it "can be accepted or declined" do
      request = build_request
      request.save!

      request.accepted!
      expect(request.reload).to be_accepted

      request.declined!
      expect(request.reload).to be_declined
    end

    it "does not let someone send a request to themselves" do
      request = build_request(receiver: jacob)

      expect(request).not_to be_valid
      expect(request.errors[:receiver]).to include("can't be yourself")
    end

    it "does not allow a second request between the same two people" do
      build_request.save!
      second = build_request

      expect(second).not_to be_valid
      expect(second.errors[:receiver]).to include("already has a buddy request with you for this event")
    end

    it "does not allow a request back the other way either" do
      build_request.save!
      reverse = build_request(sender: priya, receiver: jacob)

      expect(reverse).not_to be_valid
      expect(reverse.errors[:receiver]).to include("already has a buddy request with you for this event")
    end

    # Two requests sent at the same moment both pass the validation, so the
    # database has to stop the second one.
    it "has the database reject a request back the other way even without validations" do
      build_request.save!
      reverse = build_request(sender: priya, receiver: jacob)

      expect { reverse.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  it "needs both people to be in buddy matching for the event" do
    join_matching(jacob)
    join_matching(priya, open_to_buddies: false)
    request = build_request

    expect(request).not_to be_valid
    expect(request.errors[:base]).to include("Both of you need to be in buddy matching for this event.")
  end

  it "needs an event, a sender and a receiver" do
    request = BuddyRequest.new

    expect(request).not_to be_valid
    expect(request.errors[:event]).to include("must exist")
    expect(request.errors[:sender]).to include("must exist")
    expect(request.errors[:receiver]).to include("must exist")
  end
end
