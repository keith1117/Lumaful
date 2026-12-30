require "rails_helper"

RSpec.describe EventAttendance, "and check-in" do
  let(:event) { create(:event) }
  let(:member) { create(:user) }
  let(:attendance) { EventAttendance.new(event) }

  def checked_in_going_rsvp
    attendance.respond(member, EventRsvp::GOING).tap(&:check_in)
  end

  it "clears the check-in when a checked-in attendee switches to Maybe" do
    rsvp = checked_in_going_rsvp

    attendance.respond(member, EventRsvp::MAYBE)

    expect(rsvp.reload.checked_in_at).to be_nil
  end

  it "doesn't bring the old check-in back when they switch to Going again" do
    rsvp = checked_in_going_rsvp
    attendance.respond(member, EventRsvp::NOT_GOING)

    attendance.respond(member, EventRsvp::GOING)

    expect(rsvp.reload).not_to be_checked_in
    expect(event.event_rsvps.going.checked_in.count).to eq(0)
  end

  it "keeps the arrival time when a confirmed attendee sends Going again" do
    rsvp = checked_in_going_rsvp
    arrived_at = rsvp.reload.checked_in_at

    attendance.respond(member, EventRsvp::GOING)

    expect(rsvp.reload.checked_in_at).to eq(arrived_at)
  end
end
