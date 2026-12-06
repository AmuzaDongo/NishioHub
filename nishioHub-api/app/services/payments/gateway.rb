module Payments::Gateway
  class Unavailable < StandardError; end
  class Uncertain < Unavailable; end
  def self.client(mode=Payments::Pesapal::Configuration.mode)
    raise Unavailable,'Unsupported payment provider' unless ENV.fetch('PAYMENT_GATEWAY','pesapal')=='pesapal'
    Payments::Pesapal::Client.new(mode)
  end
end
