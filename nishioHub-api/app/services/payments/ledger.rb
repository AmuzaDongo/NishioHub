module Payments::Ledger
  ACCOUNTS=%w[gateway_receivable cash platform_revenue deferred_revenue mentor_payable refund_payable processing_expense refund_expense].freeze
  def self.post!(reference:,currency:,kind:,entries:,order:nil)
    raise ArgumentError,'Ledger must balance' unless entries.size>=2 && entries.sum{|entry|entry.fetch(:amount)}==0 && entries.all?{|entry|ACCOUNTS.include?(entry.fetch(:account))&&entry[:amount].is_a?(Integer)}
    Billing::LedgerTransaction.transaction do
      existing=Billing::LedgerTransaction.find_by(reference:reference)
      return existing if existing
      row=Billing::LedgerTransaction.create!(reference:reference,currency:currency,kind:kind,order:order)
      entries.each{|entry|row.ledger_entries.create!(entry)}
      row
    end
  end
end
