# Finds the other attendees I could meet up with at an event: they're Going,
# they joined buddy matching, and we share at least one interest.
class BuddyMatcher
  Match = Data.define(:user, :shared_interests)

  def initialize(event, user)
    @event = event
    @user = user
  end

  # Most shared interests first, then by name.
  def matches
    return [] unless looking_for_buddies?(@user)

    my_interests = @user.interests.pluck(:name)
    found = other_attendees.filter_map do |other|
      shared = (other.interests.map(&:name) & my_interests).sort
      Match.new(user: other, shared_interests: shared) if shared.any?
    end
    found.sort_by { |match| [ -match.shared_interests.size, match.user.name ] }
  end

  private
    def looking_for_buddies?(user)
      @event.event_rsvps.looking_for_buddies.exists?(user: user)
    end

    # includes(:interests) loads everyone's interests in one query instead of one per person.
    def other_attendees
      User.where(id: @event.event_rsvps.looking_for_buddies.select(:user_id))
        .where.not(id: @user.id)
        .includes(:interests)
    end
end
