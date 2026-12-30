require "rails_helper"

# The User and Event side of buddy requests.
RSpec.describe User, type: :model do
  let(:host) { User.create!(name: "Event Host", email: "host@example.test") }
  let(:event) do
    Event.create!(user: host, title: "Robotics Hackathon", starts_at: 3.days.from_now,
                  visibility: Event::PUBLIC_VISIBILITY)
  end
  let(:jacob) { looking_for_buddies("Jacob Elordi") }
  let(:priya) { looking_for_buddies("Priya Shah") }
  let(:riley) { looking_for_buddies("Riley Chen") }

  def looking_for_buddies(name)
    user = User.create!(name: name, email: "#{name.parameterize}@example.test")
    EventRsvp.create!(event: event, user: user, status: EventRsvp::GOING, open_to_buddies: true)
    user
  end

  def send_request(sender, receiver, status: "pending")
    BuddyRequest.create!(event: event, sender: sender, receiver: receiver, status: status)
  end

  describe "#buddies_for" do
    it "includes accepted requests I sent and ones I received" do
      send_request(jacob, priya, status: "accepted")
      send_request(riley, jacob, status: "accepted")

      expect(jacob.buddies_for(event)).to contain_exactly(priya, riley)
    end

    it "leaves out pending and declined requests" do
      send_request(jacob, priya)
      send_request(riley, jacob, status: "declined")

      expect(jacob.buddies_for(event)).to be_empty
    end
  end

  describe "deleting" do
    it "removes the buddy requests a user sent and received" do
      send_request(jacob, priya)
      send_request(riley, jacob)

      expect { jacob.destroy }.to change(BuddyRequest, :count).by(-2)
    end

    it "removes an event's buddy requests along with the event" do
      send_request(jacob, priya)

      expect { event.destroy }.to change(BuddyRequest, :count).by(-1)
    end
  end
end
