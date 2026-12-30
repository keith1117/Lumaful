# Lets specs call build(:user) and create(:event) without the FactoryBot. prefix.
RSpec.configure do |config|
  config.include FactoryBot::Syntax::Methods
end
