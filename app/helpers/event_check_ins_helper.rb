module EventCheckInsHelper
  ADMISSION_NOTES = { "waitlisted" => "waitlisted", "pending" => "pending approval" }.freeze

  # "Going", or "Going (waitlisted)" when the host still has to let them in.
  def check_in_rsvp_state(rsvp)
    note = ADMISSION_NOTES[rsvp.admission_state]
    note ? "#{rsvp.label} (#{note})" : rsvp.label
  end
end
