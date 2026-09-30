json.extract! event, :id, :title, :user_id, :starts_at, :location, :visibility, :created_at, :updated_at
json.url event_url(event, format: :json)
