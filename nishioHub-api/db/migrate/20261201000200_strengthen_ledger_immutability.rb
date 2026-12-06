class StrengthenLedgerImmutability < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      CREATE FUNCTION billing_entry_insertion() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM billing_ledger_transactions WHERE id=NEW.ledger_transaction_id AND xmin::text=pg_current_xact_id()::text) THEN RAISE EXCEPTION 'Cannot append to a posted financial transaction'; END IF;
        RETURN NEW; END $$;
      CREATE TRIGGER billing_entry_creation BEFORE INSERT ON billing_ledger_entries FOR EACH ROW EXECUTE FUNCTION billing_entry_insertion();
      CREATE FUNCTION billing_no_delete() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'Financial history cannot be deleted'; END $$;
      CREATE TRIGGER billing_order_no_delete BEFORE DELETE ON billing_orders FOR EACH ROW EXECUTE FUNCTION billing_no_delete();
      CREATE TRIGGER billing_payment_no_delete BEFORE DELETE ON billing_payment_attempts FOR EACH ROW EXECUTE FUNCTION billing_no_delete();
      CREATE TRIGGER billing_price_no_delete BEFORE DELETE ON billing_prices FOR EACH ROW EXECUTE FUNCTION billing_no_delete();
    SQL
  end
  def down
    execute 'DROP FUNCTION billing_entry_insertion() CASCADE; DROP FUNCTION billing_no_delete() CASCADE;'
  end
end
