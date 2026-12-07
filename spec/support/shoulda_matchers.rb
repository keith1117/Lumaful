# Lets model specs use one-line matchers such as
#   it { is_expected.to validate_presence_of(:email) }
Shoulda::Matchers.configure do |config|
  config.integrate do |with|
    with.test_framework :rspec
    with.library :rails
  end
end
