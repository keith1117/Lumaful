class EventAttendance
  def initialize(event)
    @event = event
  end

  def respond(member, status)
    confirmations = []
    rsvp = @event.with_lock do
      next unless @event.accepts_rsvps?

      response = @event.event_rsvps.find_or_initialize_by(user: member)
      was_confirmed = response.confirmed_attendance?
      response.status = status
      response.admission_state = admission_for(status, was_confirmed)
      if response.confirmed_attendance?
        unless was_confirmed
          response.confirmed_at = Time.current
          confirmations << response
        end
      else
        # No longer a confirmed attendee, so an earlier arrival no longer counts.
        response.confirmed_at = nil
        response.checked_in_at = nil
      end
      response.save!
      if was_confirmed && !response.confirmed_attendance?
        next_attendee = promote_waitlisted_attendee
        confirmations << next_attendee if next_attendee
      end
      response
    end
    confirmations.each { |confirmed| EventNotificationJob.confirm_attendance(confirmed) }
    rsvp
  end

  def approve(rsvp)
    result = @event.with_lock do
      next unless @event.accepts_rsvps?

      rsvp.reload
      next :already_confirmed if rsvp.confirmed_attendance?
      next unless rsvp.status == EventRsvp::GOING && %w[ pending waitlisted ].include?(rsvp.admission_state) && room_available?
      next unless Event.visible_to(rsvp.user).exists?(@event.id)

      confirm(rsvp)
      :confirmed
    end
    EventNotificationJob.confirm_attendance(rsvp) if result == :confirmed
    result.present?
  end

  def withdraw(rsvp)
    promoted = @event.with_lock do
      confirmed = rsvp.reload.confirmed_attendance?
      rsvp.destroy!
      promote_waitlisted_attendee if confirmed && @event.accepts_rsvps?
    end
    EventNotificationJob.confirm_attendance(promoted) if promoted
  end

  private

  def admission_for(status, was_confirmed)
    return unless status == EventRsvp::GOING
    return "confirmed" if was_confirmed
    return "pending" if @event.approval_required?

    room_available? ? "confirmed" : "waitlisted"
  end

  def room_available?
    @event.capacity.nil? || @event.event_rsvps.confirmed.count < @event.capacity
  end

  def promote_waitlisted_attendee
    return unless room_available?

    candidate = @event.event_rsvps.going.where(admission_state: "waitlisted").includes(:user).order(:created_at, :id).find do |rsvp|
      Event.visible_to(rsvp.user).exists?(@event.id)
    end
    confirm(candidate) if candidate
  end

  def confirm(rsvp)
    rsvp.update!(admission_state: "confirmed", confirmed_at: Time.current)
    rsvp
  end
end
