module Payments::Notifications
  def self.send(event,order,key:nil)
    EmailDelivery.record!(event:event,recipient:order.payer.email,user:order.payer,source:order,key:"billing-#{event}-#{order.id}-#{key}")
  end
end
