# Maps human-readable page names used in feature files (e.g. "the events page")
# to Rails paths, so steps like `Given I am on the events page` stay readable.
#
# Add a `when` clause for each new page your features refer to.
module NavigationHelpers
  def path_to(page_name)
    case page_name
    when /^the home\s?page$/
      "/"
    when /^the events page$/
      events_path
    when /^the new event page$/
      new_event_path
    when /^the event page for "(.+)"$/
      event_path(Event.find_by!(title: $1))
    when /^the edit page for "(.+)"$/
      edit_event_path(Event.find_by!(title: $1))
    when /^the users page$/
      users_path
    when /^the sign ?up page$/
      respond_to?(:new_user_registration_path) ? new_user_registration_path : new_user_path
    else
      raise "Can't find mapping from \"#{page_name}\" to a path.\n" \
            "Add a mapping in #{__FILE__}"
    end
  end
end

World(NavigationHelpers)
