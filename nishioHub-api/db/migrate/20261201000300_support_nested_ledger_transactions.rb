class SupportNestedLedgerTransactions < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      CREATE OR REPLACE FUNCTION billing_entry_insertion() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM billing_ledger_transactions WHERE id=NEW.ledger_transaction_id AND pg_xact_status(xmin::text::xid8)='in progress') THEN RAISE EXCEPTION 'Cannot append to a posted financial transaction'; END IF;
        RETURN NEW; END $$;
    SQL
  end
  def down
    execute <<~SQL
      CREATE OR REPLACE FUNCTION billing_entry_insertion() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM billing_ledger_transactions WHERE id=NEW.ledger_transaction_id AND xmin::text=pg_current_xact_id()::text) THEN RAISE EXCEPTION 'Cannot append to a posted financial transaction'; END IF;
        RETURN NEW; END $$;
    SQL
  end
end
