module SubscriptionsHelper
  def billing_date(time)
    time.to_date.strftime("%B %-d, %Y")
  end
end
