FactoryBot.define do
  factory :event do
    user
    sequence(:title) { |n| "Event #{n}" }
    starts_at { 3.days.from_now }
    location { "70 Washington Square S, New York, NY" }
    visibility { 0 }
  end
end
