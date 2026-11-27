module EventMapFixtures
  COLUMNS = {
    online: [ :boolean, { default: false } ],
    latitude: [ :decimal, { precision: 10, scale: 6 } ],
    longitude: [ :decimal, { precision: 10, scale: 6 } ],
    status: [ :integer, { default: 0 } ],
    canceled_at: [ :datetime, {} ],
    ends_at: [ :datetime, {} ]
  }.freeze

  def self.with_event_columns
    raise "Event map fixtures require the Rails test environment." unless Rails.env.test?

    added_columns = false
    Event.with_connection do |connection|
      # Queries against the temporary columns must not be cached for later scenarios.
      connection.unprepared_statement do
        connection.transaction(requires_new: true) do
          COLUMNS.each do |column, (type, options)|
            next if connection.column_exists?(:events, column)

            added_columns = true
            connection.add_column(:events, column, type, **options)
          end
          Event.reset_column_information if added_columns

          yield
          raise ActiveRecord::Rollback
        end
      end
    end
  ensure
    Event.reset_column_information if added_columns
  end
end

Around("@event_map") do |_scenario, run|
  EventMapFixtures.with_event_columns { run.call }
end
