require "timeout"

# Concurrent requests need committed fixtures visible to each connection.
# Opt out of cucumber-rails' transaction hook only for the concurrency scenario.
Around("@concurrent_check_in") do |_scenario, block|
  cleaner = DatabaseCleaner[:active_record]
  cleaner.clean_with(:truncation)
  block.call
ensure
  cleaner.clean_with(:truncation)
end
