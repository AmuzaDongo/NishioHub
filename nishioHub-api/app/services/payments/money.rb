require 'bigdecimal'
module Payments::Money
  CURRENCIES=%w[UGX USD EUR GBP KES TZS CAD AUD].freeze
  def self.scale(currency)
    raise ArgumentError,'Unsupported currency' unless CURRENCIES.include?(currency)
    currency=='UGX' ? 1 : 100
  end
  def self.minor(value,currency)
    decimal=BigDecimal(value.to_s)*scale(currency)
    raise ArgumentError,'Invalid money amount' unless decimal.finite? && decimal>=0 && decimal.frac.zero?
    decimal.to_i
  end
  def self.major(value,currency) = (BigDecimal(value.to_s)/scale(currency)).to_s('F')
end
