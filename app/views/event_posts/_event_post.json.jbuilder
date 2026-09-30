json.extract! event_post, :id, :event_id, :user_id, :body, :created_at, :updated_at
json.url event_post_url(event_post, format: :json)
