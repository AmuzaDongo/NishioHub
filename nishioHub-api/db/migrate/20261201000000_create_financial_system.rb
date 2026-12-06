class CreateFinancialSystem < ActiveRecord::Migration[8.1]
  def change
    create_table :billing_plans do |t|
      t.string :name, null:false
      t.string :audience, null:false, default:'individual'
      t.jsonb :features, null:false, default:[]
      t.integer :seat_limit
      t.boolean :published, null:false, default:false
      t.timestamps
    end
    create_table :billing_prices do |t|
      t.references :plan, null:false, foreign_key:{to_table: :billing_plans}
      t.bigint :amount, null:false
      t.string :currency, null:false, default:'UGX'
      t.integer :months, null:false, default:1
      t.string :eligibility, null:false, default:'all'
      t.boolean :active, null:false, default:true
      t.datetime :effective_at, null:false
      t.timestamps
    end
    create_table :billing_offerings do |t|
      t.references :source, polymorphic:true, null:false
      t.string :title, null:false
      t.bigint :amount, null:false
      t.string :currency, null:false, default:'UGX'
      t.boolean :published, null:false, default:false
      t.text :policy, null:false, default:''
      t.timestamps
    end
    add_index :billing_offerings, [:source_type,:source_id],unique:true
    create_table :billing_commission_rules do |t|
      t.string :scope_type, null:false, default:'global'
      t.bigint :scope_id
      t.integer :basis_points, null:false
      t.datetime :effective_at, null:false
      t.datetime :ends_at
      t.references :created_by, null:false, foreign_key:{to_table: :users}
      t.timestamps
    end
    create_table :billing_orders do |t|
      t.string :reference, null:false
      t.references :payer, null:false, foreign_key:{to_table: :users}
      t.references :beneficiary, null:false, foreign_key:{to_table: :users}
      t.references :provider, foreign_key:{to_table: :users}
      t.references :source, polymorphic:true, null:false
      t.string :category, null:false
      t.string :title, null:false
      t.string :currency, null:false
      t.bigint :subtotal, null:false
      t.bigint :discount, null:false, default:0
      t.bigint :funding, null:false, default:0
      t.bigint :tax, null:false, default:0
      t.bigint :total, null:false
      t.integer :commission_bps, null:false, default:0
      t.bigint :commission_amount, null:false, default:0
      t.string :status, null:false, default:'pending'
      t.string :idempotency_key, null:false
      t.jsonb :snapshot, null:false, default:{}
      t.datetime :paid_at
      t.datetime :fulfilled_at
      t.datetime :expires_at, null:false
      t.timestamps
    end
    add_index :billing_orders,:reference,unique:true
    add_index :billing_orders,[:payer_id,:idempotency_key],unique:true
    create_table :billing_payment_attempts do |t|
      t.references :order, null:false, foreign_key:{to_table: :billing_orders}
      t.string :reference, null:false
      t.string :provider, null:false, default:'pesapal'
      t.string :mode, null:false
      t.string :tracking_id
      t.text :checkout_url
      t.string :status, null:false, default:'created'
      t.string :provider_status
      t.string :payment_method
      t.string :confirmation_code
      t.string :error_code
      t.datetime :verified_at
      t.datetime :submitted_at
      t.timestamps
    end
    add_index :billing_payment_attempts,:reference,unique:true
    add_index :billing_payment_attempts,[:mode,:tracking_id],unique:true,where:'tracking_id IS NOT NULL'
    add_index :billing_payment_attempts,:order_id,unique:true,where:"status IN ('created','submitting','pending','uncertain')",name:'billing_one_active_attempt'
    create_table :billing_gateway_events do |t|
      t.references :payment_attempt, null:false, foreign_key:{to_table: :billing_payment_attempts}
      t.string :fingerprint, null:false
      t.jsonb :details, null:false, default:{}
      t.timestamps
    end
    add_index :billing_gateway_events,:fingerprint,unique:true
    create_table :billing_ledger_transactions do |t|
      t.string :reference, null:false
      t.string :currency, null:false
      t.references :order, foreign_key:{to_table: :billing_orders}
      t.string :kind, null:false
      t.timestamps
    end
    add_index :billing_ledger_transactions,:reference,unique:true
    create_table :billing_ledger_entries do |t|
      t.references :ledger_transaction, null:false,foreign_key:{to_table: :billing_ledger_transactions}
      t.string :account, null:false
      t.references :owner,foreign_key:{to_table: :users}
      t.bigint :amount, null:false
      t.timestamps
    end
    create_table :billing_documents do |t|
      t.references :order, null:false,foreign_key:{to_table: :billing_orders}
      t.string :kind, null:false
      t.string :reference, null:false
      t.jsonb :snapshot, null:false,default:{}
      t.timestamps
    end
    add_index :billing_documents,[:order_id,:kind],unique:true
    add_index :billing_documents,:reference,unique:true
    create_table :billing_subscriptions do |t|
      t.references :payer,null:false,foreign_key:{to_table: :users}
      t.references :beneficiary,null:false,foreign_key:{to_table: :users}
      t.references :plan,null:false,foreign_key:{to_table: :billing_plans}
      t.references :price,null:false,foreign_key:{to_table: :billing_prices}
      t.references :order,null:false,foreign_key:{to_table: :billing_orders}
      t.datetime :starts_at,null:false
      t.datetime :ends_at,null:false
      t.datetime :cancelled_at
      t.jsonb :features,null:false,default:[]
      t.integer :seat_limit
      t.timestamps
    end
    add_index :billing_subscriptions,:order_id,unique:true,name: :billing_subscription_order_unique
    create_table :billing_earnings do |t|
      t.references :order,null:false,foreign_key:{to_table: :billing_orders}
      t.references :mentor,null:false,foreign_key:{to_table: :users}
      t.bigint :gross,null:false
      t.bigint :commission,null:false
      t.bigint :amount,null:false
      t.string :currency,null:false
      t.string :status,null:false,default:'pending'
      t.datetime :settled_at
      t.datetime :available_at
      t.timestamps
    end
    add_index :billing_earnings,:order_id,unique:true,name: :billing_earning_order_unique
    create_table :billing_requests do |t|
      t.string :kind,null:false
      t.references :requester,null:false,foreign_key:{to_table: :users}
      t.references :order,foreign_key:{to_table: :billing_orders}
      t.references :approver,foreign_key:{to_table: :users}
      t.bigint :amount,null:false
      t.string :currency,null:false
      t.string :status,null:false,default:'requested'
      t.text :reason,null:false
      t.string :evidence_reference
      t.datetime :approved_at
      t.datetime :completed_at
      t.timestamps
    end
    create_table :billing_audit_logs do |t|
      t.references :actor,foreign_key:{to_table: :users}
      t.string :action,null:false
      t.references :target,polymorphic:true,null:false
      t.jsonb :details,null:false,default:{}
      t.timestamps
    end
    create_table :billing_authorizations do |t|
      t.references :payer,null:false,foreign_key:{to_table: :users}
      t.references :beneficiary,null:false,foreign_key:{to_table: :users}
      t.references :verified_by,null:false,foreign_key:{to_table: :users}
      t.string :relationship,null:false
      t.datetime :expires_at,null:false
      t.text :evidence_reference,null:false
      t.timestamps
    end
    add_check_constraint :billing_prices,'amount >= 0 AND months > 0 AND months <= 120',name:'billing_price_bounds'
    add_check_constraint :billing_offerings,'amount >= 0',name:'billing_offering_bounds'
    add_check_constraint :billing_commission_rules,'basis_points BETWEEN 0 AND 10000',name:'billing_commission_bounds'
    add_check_constraint :billing_orders,'subtotal >= 0 AND discount >= 0 AND funding >= 0 AND tax >= 0 AND total = subtotal - discount - funding + tax AND total >= 0 AND commission_amount BETWEEN 0 AND total AND commission_bps BETWEEN 0 AND 10000',name:'billing_order_money'
    add_check_constraint :billing_earnings,'amount = gross - commission AND amount >= 0 AND commission >= 0',name:'billing_earning_money'
    add_check_constraint :billing_requests,'amount > 0',name:'billing_request_money'
    add_column :system_settings,:finance_config,:jsonb,null:false,default:{'commission_bps'=>1500,'payout_minimum'=>25000,'dispute_days'=>7,'grace_days'=>0,'pricing_minimum'=>0,'pricing_maximum'=>50000000}
    reversible do |dir|
      dir.up do
        execute <<~SQL
          CREATE FUNCTION billing_immutable() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'Financial records are append-only'; END $$;
          CREATE TRIGGER billing_immutable_ledger BEFORE UPDATE OR DELETE ON billing_ledger_entries FOR EACH ROW EXECUTE FUNCTION billing_immutable();
          CREATE TRIGGER billing_immutable_transactions BEFORE UPDATE OR DELETE ON billing_ledger_transactions FOR EACH ROW EXECUTE FUNCTION billing_immutable();
          CREATE TRIGGER billing_immutable_documents BEFORE UPDATE OR DELETE ON billing_documents FOR EACH ROW EXECUTE FUNCTION billing_immutable();
          CREATE TRIGGER billing_immutable_audits BEFORE UPDATE OR DELETE ON billing_audit_logs FOR EACH ROW EXECUTE FUNCTION billing_immutable();
          CREATE FUNCTION billing_balanced() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN
            IF (SELECT COALESCE(SUM(amount),0) FROM billing_ledger_entries WHERE ledger_transaction_id=NEW.id) <> 0 OR (SELECT COUNT(*) FROM billing_ledger_entries WHERE ledger_transaction_id=NEW.id) < 2 THEN RAISE EXCEPTION 'Unbalanced financial transaction'; END IF;
            RETURN NULL; END $$;
          CREATE CONSTRAINT TRIGGER billing_balance AFTER INSERT ON billing_ledger_transactions DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION billing_balanced();
          CREATE FUNCTION billing_fixed_price() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN
            IF ROW(NEW.payer_id,NEW.beneficiary_id,NEW.provider_id,NEW.source_type,NEW.source_id,NEW.currency,NEW.subtotal,NEW.discount,NEW.funding,NEW.tax,NEW.total,NEW.commission_bps,NEW.commission_amount,NEW.snapshot,NEW.title) IS DISTINCT FROM ROW(OLD.payer_id,OLD.beneficiary_id,OLD.provider_id,OLD.source_type,OLD.source_id,OLD.currency,OLD.subtotal,OLD.discount,OLD.funding,OLD.tax,OLD.total,OLD.commission_bps,OLD.commission_amount,OLD.snapshot,OLD.title) THEN RAISE EXCEPTION 'Order pricing is immutable'; END IF; RETURN NEW; END $$;
          CREATE TRIGGER billing_order_snapshot BEFORE UPDATE ON billing_orders FOR EACH ROW EXECUTE FUNCTION billing_fixed_price();
        SQL
      end
      dir.down do
        execute 'DROP FUNCTION billing_fixed_price() CASCADE; DROP FUNCTION billing_balanced() CASCADE; DROP FUNCTION billing_immutable() CASCADE;'
      end
    end
  end
end
