require "timeout"

module CheckInAuthentication
  def sign_in_for_check_in(email, browser: page)
    browser.visit Rails.application.routes.url_helpers.new_user_session_path
    browser.fill_in "Email", with: email
    browser.fill_in "Password", with: AccountBddHelpers::BDD_PASSWORD
    browser.click_button "Log in"
    expect(browser).to have_content("Signed in successfully.")
  end
end

World(CheckInAuthentication)

# Concurrent requests need committed fixtures visible to each connection.
# Opt out of cucumber-rails' transaction hook only for the concurrency scenario.
Around("@concurrent_check_in") do |_scenario, block|
  cleaner = DatabaseCleaner[:active_record]
  cleaner.clean_with(:truncation)
  block.call
ensure
  cleaner.clean_with(:truncation)
end
