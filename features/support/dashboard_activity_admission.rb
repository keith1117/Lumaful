module DashboardBddAdmissionState
  def self.set(rsvp, state)
    if rsvp.has_attribute?(:admission_state)
      rsvp.update!(admission_state: state)
    else
      # The scaffold stores the response but does not have an admission column yet.
      (Thread.current[:dashboard_bdd_admission_states] ||= {})[rsvp.id] = state
    end
  end

  def admission_state
    state = Thread.current[:dashboard_bdd_admission_states]&.[](id)
    return state if state

    super if defined?(super)
  end
end

EventRsvp.prepend(DashboardBddAdmissionState)

After("@activity_stream") do
  Thread.current[:dashboard_bdd_admission_states] = nil
end
