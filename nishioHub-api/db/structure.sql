SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: billing_balanced(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.billing_balanced() RETURNS trigger
    LANGUAGE plpgsql
    AS $$ BEGIN
  IF (SELECT COALESCE(SUM(amount),0) FROM billing_ledger_entries WHERE ledger_transaction_id=NEW.id) <> 0 OR (SELECT COUNT(*) FROM billing_ledger_entries WHERE ledger_transaction_id=NEW.id) < 2 THEN RAISE EXCEPTION 'Unbalanced financial transaction'; END IF;
  RETURN NULL; END $$;


--
-- Name: billing_entry_insertion(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.billing_entry_insertion() RETURNS trigger
    LANGUAGE plpgsql
    AS $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM billing_ledger_transactions WHERE id=NEW.ledger_transaction_id AND pg_xact_status(xmin::text::xid8)='in progress') THEN RAISE EXCEPTION 'Cannot append to a posted financial transaction'; END IF;
  RETURN NEW; END $$;


--
-- Name: billing_fixed_price(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.billing_fixed_price() RETURNS trigger
    LANGUAGE plpgsql
    AS $$ BEGIN
  IF ROW(NEW.payer_id,NEW.beneficiary_id,NEW.provider_id,NEW.source_type,NEW.source_id,NEW.currency,NEW.subtotal,NEW.discount,NEW.funding,NEW.tax,NEW.total,NEW.commission_bps,NEW.commission_amount,NEW.snapshot,NEW.title) IS DISTINCT FROM ROW(OLD.payer_id,OLD.beneficiary_id,OLD.provider_id,OLD.source_type,OLD.source_id,OLD.currency,OLD.subtotal,OLD.discount,OLD.funding,OLD.tax,OLD.total,OLD.commission_bps,OLD.commission_amount,OLD.snapshot,OLD.title) THEN RAISE EXCEPTION 'Order pricing is immutable'; END IF; RETURN NEW; END $$;


--
-- Name: billing_immutable(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.billing_immutable() RETURNS trigger
    LANGUAGE plpgsql
    AS $$ BEGIN RAISE EXCEPTION 'Financial records are append-only'; END $$;


--
-- Name: billing_no_delete(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.billing_no_delete() RETURNS trigger
    LANGUAGE plpgsql
    AS $$ BEGIN RAISE EXCEPTION 'Financial history cannot be deleted'; END $$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: account_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.account_settings (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    appearance character varying DEFAULT 'light'::character varying NOT NULL,
    show_online_status boolean DEFAULT true NOT NULL,
    allow_contact_requests boolean DEFAULT true NOT NULL,
    learning_format character varying DEFAULT 'mixed'::character varying NOT NULL,
    weekly_learning_minutes integer DEFAULT 120 NOT NULL,
    session_preference character varying DEFAULT 'online'::character varying NOT NULL,
    mentorship_focus character varying(200) DEFAULT ''::character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: account_settings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.account_settings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: account_settings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.account_settings_id_seq OWNED BY public.account_settings.id;


--
-- Name: achievement_awards; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.achievement_awards (
    id bigint NOT NULL,
    achievement_definition_id bigint NOT NULL,
    user_id bigint NOT NULL,
    platform_program_id bigint,
    issuer_id bigint,
    issuer_name character varying NOT NULL,
    identifier character varying NOT NULL,
    title character varying NOT NULL,
    description text,
    kind character varying NOT NULL,
    icon character varying NOT NULL,
    color character varying NOT NULL,
    awarded_at timestamp(6) without time zone NOT NULL,
    revoked_at timestamp(6) without time zone,
    revocation_reason text,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    criteria_snapshot text,
    cohort_label character varying,
    final_score numeric(5,2)
);


--
-- Name: achievement_awards_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.achievement_awards_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: achievement_awards_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.achievement_awards_id_seq OWNED BY public.achievement_awards.id;


--
-- Name: achievement_criteria; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.achievement_criteria (
    id bigint NOT NULL,
    achievement_award_id bigint NOT NULL,
    title character varying NOT NULL,
    category character varying DEFAULT 'other'::character varying NOT NULL,
    completed_units integer DEFAULT 0 NOT NULL,
    target_units integer DEFAULT 1 NOT NULL,
    completed_at timestamp(6) without time zone,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: achievement_criteria_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.achievement_criteria_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: achievement_criteria_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.achievement_criteria_id_seq OWNED BY public.achievement_criteria.id;


--
-- Name: achievement_definitions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.achievement_definitions (
    id bigint NOT NULL,
    title character varying NOT NULL,
    description text,
    criteria text,
    kind character varying NOT NULL,
    icon character varying DEFAULT 'trophy'::character varying NOT NULL,
    color character varying DEFAULT 'purple'::character varying NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: achievement_definitions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.achievement_definitions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: achievement_definitions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.achievement_definitions_id_seq OWNED BY public.achievement_definitions.id;


--
-- Name: achievement_goal_links; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.achievement_goal_links (
    id bigint NOT NULL,
    achievement_key character varying(150) NOT NULL,
    mentee_goal_id bigint NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: achievement_goal_links_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.achievement_goal_links_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: achievement_goal_links_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.achievement_goal_links_id_seq OWNED BY public.achievement_goal_links.id;


--
-- Name: achievement_notes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.achievement_notes (
    id bigint NOT NULL,
    achievement_key character varying(150) NOT NULL,
    author_id bigint,
    author_name character varying NOT NULL,
    body text NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: achievement_notes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.achievement_notes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: achievement_notes_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.achievement_notes_id_seq OWNED BY public.achievement_notes.id;


--
-- Name: active_storage_attachments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_attachments (
    id bigint NOT NULL,
    name character varying NOT NULL,
    record_type character varying NOT NULL,
    record_id bigint NOT NULL,
    blob_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: active_storage_attachments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.active_storage_attachments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: active_storage_attachments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.active_storage_attachments_id_seq OWNED BY public.active_storage_attachments.id;


--
-- Name: active_storage_blobs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_blobs (
    id bigint NOT NULL,
    key character varying NOT NULL,
    filename character varying NOT NULL,
    content_type character varying,
    metadata text,
    service_name character varying NOT NULL,
    byte_size bigint NOT NULL,
    checksum character varying,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: active_storage_blobs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.active_storage_blobs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: active_storage_blobs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.active_storage_blobs_id_seq OWNED BY public.active_storage_blobs.id;


--
-- Name: active_storage_variant_records; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_variant_records (
    id bigint NOT NULL,
    blob_id bigint NOT NULL,
    variation_digest character varying NOT NULL
);


--
-- Name: active_storage_variant_records_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.active_storage_variant_records_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: active_storage_variant_records_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.active_storage_variant_records_id_seq OWNED BY public.active_storage_variant_records.id;


--
-- Name: administration_audits; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.administration_audits (
    id bigint NOT NULL,
    actor_id bigint,
    actor_name character varying NOT NULL,
    action character varying NOT NULL,
    target_type character varying NOT NULL,
    target_id bigint,
    changeset jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: administration_audits_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.administration_audits_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: administration_audits_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.administration_audits_id_seq OWNED BY public.administration_audits.id;


--
-- Name: ar_internal_metadata; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ar_internal_metadata (
    key character varying NOT NULL,
    value character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: availability_slots; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.availability_slots (
    id integer NOT NULL,
    mentor_id integer NOT NULL,
    starts_at timestamp(6) without time zone NOT NULL,
    ends_at timestamp(6) without time zone NOT NULL,
    is_booked boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: availability_slots_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.availability_slots_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: availability_slots_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.availability_slots_id_seq OWNED BY public.availability_slots.id;


--
-- Name: billing_audit_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_audit_logs (
    id bigint NOT NULL,
    actor_id bigint,
    action character varying NOT NULL,
    target_type character varying NOT NULL,
    target_id bigint NOT NULL,
    details jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: billing_audit_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_audit_logs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_audit_logs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_audit_logs_id_seq OWNED BY public.billing_audit_logs.id;


--
-- Name: billing_authorizations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_authorizations (
    id bigint NOT NULL,
    payer_id bigint NOT NULL,
    beneficiary_id bigint NOT NULL,
    verified_by_id bigint NOT NULL,
    relationship character varying NOT NULL,
    expires_at timestamp(6) without time zone NOT NULL,
    evidence_reference text NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: billing_authorizations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_authorizations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_authorizations_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_authorizations_id_seq OWNED BY public.billing_authorizations.id;


--
-- Name: billing_commission_rules; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_commission_rules (
    id bigint NOT NULL,
    scope_type character varying DEFAULT 'global'::character varying NOT NULL,
    scope_id bigint,
    basis_points integer NOT NULL,
    effective_at timestamp(6) without time zone NOT NULL,
    ends_at timestamp(6) without time zone,
    created_by_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT billing_commission_bounds CHECK (((basis_points >= 0) AND (basis_points <= 10000)))
);


--
-- Name: billing_commission_rules_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_commission_rules_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_commission_rules_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_commission_rules_id_seq OWNED BY public.billing_commission_rules.id;


--
-- Name: billing_documents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_documents (
    id bigint NOT NULL,
    order_id bigint NOT NULL,
    kind character varying NOT NULL,
    reference character varying NOT NULL,
    snapshot jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: billing_documents_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_documents_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_documents_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_documents_id_seq OWNED BY public.billing_documents.id;


--
-- Name: billing_earnings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_earnings (
    id bigint NOT NULL,
    order_id bigint NOT NULL,
    mentor_id bigint NOT NULL,
    gross bigint NOT NULL,
    commission bigint NOT NULL,
    amount bigint NOT NULL,
    currency character varying NOT NULL,
    status character varying DEFAULT 'pending'::character varying NOT NULL,
    settled_at timestamp(6) without time zone,
    available_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT billing_earning_money CHECK (((amount = (gross - commission)) AND (amount >= 0) AND (commission >= 0)))
);


--
-- Name: billing_earnings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_earnings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_earnings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_earnings_id_seq OWNED BY public.billing_earnings.id;


--
-- Name: billing_gateway_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_gateway_events (
    id bigint NOT NULL,
    payment_attempt_id bigint NOT NULL,
    fingerprint character varying NOT NULL,
    details jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: billing_gateway_events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_gateway_events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_gateway_events_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_gateway_events_id_seq OWNED BY public.billing_gateway_events.id;


--
-- Name: billing_ledger_entries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_ledger_entries (
    id bigint NOT NULL,
    ledger_transaction_id bigint NOT NULL,
    account character varying NOT NULL,
    owner_id bigint,
    amount bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: billing_ledger_entries_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_ledger_entries_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_ledger_entries_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_ledger_entries_id_seq OWNED BY public.billing_ledger_entries.id;


--
-- Name: billing_ledger_transactions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_ledger_transactions (
    id bigint NOT NULL,
    reference character varying NOT NULL,
    currency character varying NOT NULL,
    order_id bigint,
    kind character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: billing_ledger_transactions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_ledger_transactions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_ledger_transactions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_ledger_transactions_id_seq OWNED BY public.billing_ledger_transactions.id;


--
-- Name: billing_offerings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_offerings (
    id bigint NOT NULL,
    source_type character varying NOT NULL,
    source_id bigint NOT NULL,
    title character varying NOT NULL,
    amount bigint NOT NULL,
    currency character varying DEFAULT 'UGX'::character varying NOT NULL,
    published boolean DEFAULT false NOT NULL,
    policy text DEFAULT ''::text NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    archived_at timestamp(6) without time zone,
    lock_version integer DEFAULT 0 NOT NULL,
    CONSTRAINT billing_offering_bounds CHECK ((amount >= 0))
);


--
-- Name: billing_offerings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_offerings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_offerings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_offerings_id_seq OWNED BY public.billing_offerings.id;


--
-- Name: billing_orders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_orders (
    id bigint NOT NULL,
    reference character varying NOT NULL,
    payer_id bigint NOT NULL,
    beneficiary_id bigint NOT NULL,
    provider_id bigint,
    source_type character varying NOT NULL,
    source_id bigint NOT NULL,
    category character varying NOT NULL,
    title character varying NOT NULL,
    currency character varying NOT NULL,
    subtotal bigint NOT NULL,
    discount bigint DEFAULT 0 NOT NULL,
    funding bigint DEFAULT 0 NOT NULL,
    tax bigint DEFAULT 0 NOT NULL,
    total bigint NOT NULL,
    commission_bps integer DEFAULT 0 NOT NULL,
    commission_amount bigint DEFAULT 0 NOT NULL,
    status character varying DEFAULT 'pending'::character varying NOT NULL,
    idempotency_key character varying NOT NULL,
    snapshot jsonb DEFAULT '{}'::jsonb NOT NULL,
    paid_at timestamp(6) without time zone,
    fulfilled_at timestamp(6) without time zone,
    expires_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT billing_order_money CHECK (((subtotal >= 0) AND (discount >= 0) AND (funding >= 0) AND (tax >= 0) AND (total = (((subtotal - discount) - funding) + tax)) AND (total >= 0) AND ((commission_amount >= 0) AND (commission_amount <= total)) AND ((commission_bps >= 0) AND (commission_bps <= 10000))))
);


--
-- Name: billing_orders_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_orders_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_orders_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_orders_id_seq OWNED BY public.billing_orders.id;


--
-- Name: billing_payment_attempts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_payment_attempts (
    id bigint NOT NULL,
    order_id bigint NOT NULL,
    reference character varying NOT NULL,
    provider character varying DEFAULT 'pesapal'::character varying NOT NULL,
    mode character varying NOT NULL,
    tracking_id character varying,
    checkout_url text,
    status character varying DEFAULT 'created'::character varying NOT NULL,
    provider_status character varying,
    payment_method character varying,
    confirmation_code character varying,
    error_code character varying,
    verified_at timestamp(6) without time zone,
    submitted_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: billing_payment_attempts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_payment_attempts_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_payment_attempts_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_payment_attempts_id_seq OWNED BY public.billing_payment_attempts.id;


--
-- Name: billing_payout_methods; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_payout_methods (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    label character varying NOT NULL,
    encrypted_details text NOT NULL,
    verified_by_id bigint,
    verified_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: billing_payout_methods_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_payout_methods_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_payout_methods_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_payout_methods_id_seq OWNED BY public.billing_payout_methods.id;


--
-- Name: billing_plans; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_plans (
    id bigint NOT NULL,
    name character varying NOT NULL,
    audience character varying DEFAULT 'individual'::character varying NOT NULL,
    features jsonb DEFAULT '[]'::jsonb NOT NULL,
    seat_limit integer,
    published boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    presentation jsonb DEFAULT '{}'::jsonb NOT NULL,
    archived_at timestamp(6) without time zone,
    lock_version integer DEFAULT 0 NOT NULL
);


--
-- Name: billing_plans_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_plans_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_plans_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_plans_id_seq OWNED BY public.billing_plans.id;


--
-- Name: billing_prices; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_prices (
    id bigint NOT NULL,
    plan_id bigint NOT NULL,
    amount bigint NOT NULL,
    currency character varying DEFAULT 'UGX'::character varying NOT NULL,
    months integer DEFAULT 1 NOT NULL,
    eligibility character varying DEFAULT 'all'::character varying NOT NULL,
    active boolean DEFAULT true NOT NULL,
    effective_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT billing_price_bounds CHECK (((amount >= 0) AND (months > 0) AND (months <= 120)))
);


--
-- Name: billing_prices_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_prices_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_prices_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_prices_id_seq OWNED BY public.billing_prices.id;


--
-- Name: billing_requests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_requests (
    id bigint NOT NULL,
    kind character varying NOT NULL,
    requester_id bigint NOT NULL,
    order_id bigint,
    approver_id bigint,
    amount bigint NOT NULL,
    currency character varying NOT NULL,
    status character varying DEFAULT 'requested'::character varying NOT NULL,
    reason text NOT NULL,
    evidence_reference character varying,
    approved_at timestamp(6) without time zone,
    completed_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    details jsonb DEFAULT '{}'::jsonb NOT NULL,
    CONSTRAINT billing_request_money CHECK ((amount > 0))
);


--
-- Name: billing_requests_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_requests_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_requests_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_requests_id_seq OWNED BY public.billing_requests.id;


--
-- Name: billing_subscriptions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_subscriptions (
    id bigint NOT NULL,
    payer_id bigint NOT NULL,
    beneficiary_id bigint NOT NULL,
    plan_id bigint NOT NULL,
    price_id bigint NOT NULL,
    order_id bigint NOT NULL,
    starts_at timestamp(6) without time zone NOT NULL,
    ends_at timestamp(6) without time zone NOT NULL,
    cancelled_at timestamp(6) without time zone,
    features jsonb DEFAULT '[]'::jsonb NOT NULL,
    seat_limit integer,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: billing_subscriptions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.billing_subscriptions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: billing_subscriptions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.billing_subscriptions_id_seq OWNED BY public.billing_subscriptions.id;


--
-- Name: booking_participants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.booking_participants (
    id bigint NOT NULL,
    booking_id bigint NOT NULL,
    user_id bigint NOT NULL,
    attended boolean,
    recorded_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: booking_participants_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.booking_participants_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: booking_participants_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.booking_participants_id_seq OWNED BY public.booking_participants.id;


--
-- Name: bookings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bookings (
    id integer NOT NULL,
    service_id integer NOT NULL,
    mentee_id integer NOT NULL,
    mentor_id integer NOT NULL,
    status character varying(20) DEFAULT 'pending'::character varying NOT NULL,
    scheduled_at timestamp(6) without time zone NOT NULL,
    duration integer NOT NULL,
    total_price numeric(10,2) NOT NULL,
    payment_status character varying(20) DEFAULT 'pending'::character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    platform_program_id bigint,
    session_category_id bigint,
    session_title character varying(100),
    session_description text,
    format character varying DEFAULT 'online'::character varying NOT NULL,
    location character varying(500),
    meeting_url character varying(2048),
    objectives jsonb DEFAULT '[]'::jsonb NOT NULL,
    session_tags jsonb DEFAULT '[]'::jsonb NOT NULL,
    registration_opens_at timestamp(6) without time zone,
    registration_closes_at timestamp(6) without time zone,
    feedback_opens_at timestamp(6) without time zone,
    feedback_closes_at timestamp(6) without time zone,
    billing_currency character varying(3)
);


--
-- Name: bookings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.bookings_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: bookings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.bookings_id_seq OWNED BY public.bookings.id;


--
-- Name: categories; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.categories (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    is_active boolean DEFAULT true,
    created_at timestamp(6) without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp(6) without time zone,
    slug character varying(100) NOT NULL,
    description text,
    icon_path character varying(255),
    topics jsonb DEFAULT '[]'::jsonb,
    "position" integer DEFAULT 0 NOT NULL,
    parent_id integer,
    image_alt character varying(150)
);


--
-- Name: categories_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.categories_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: categories_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.categories_id_seq OWNED BY public.categories.id;


--
-- Name: chat_messages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.chat_messages (
    id bigint NOT NULL,
    conversation_id bigint NOT NULL,
    sender_id integer NOT NULL,
    content text,
    client_nonce character varying(100),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: chat_messages_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.chat_messages_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: chat_messages_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.chat_messages_id_seq OWNED BY public.chat_messages.id;


--
-- Name: conversation_memberships; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.conversation_memberships (
    id bigint NOT NULL,
    conversation_id bigint NOT NULL,
    user_id integer NOT NULL,
    last_read_message_id bigint DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    starred boolean DEFAULT false NOT NULL,
    archived boolean DEFAULT false NOT NULL,
    muted boolean DEFAULT false NOT NULL,
    deleted_at timestamp(6) without time zone,
    deleted_through_message_id bigint DEFAULT 0 NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL
);


--
-- Name: conversation_memberships_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.conversation_memberships_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: conversation_memberships_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.conversation_memberships_id_seq OWNED BY public.conversation_memberships.id;


--
-- Name: conversations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.conversations (
    id bigint NOT NULL,
    creator_id integer NOT NULL,
    kind character varying DEFAULT 'direct'::character varying NOT NULL,
    title character varying(150),
    direct_key character varying,
    last_message_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    platform_program_id bigint,
    cohort_label character varying(150)
);


--
-- Name: conversations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.conversations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: conversations_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.conversations_id_seq OWNED BY public.conversations.id;


--
-- Name: email_deliveries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.email_deliveries (
    id bigint NOT NULL,
    user_id bigint,
    recipient_email character varying NOT NULL,
    sender_email character varying NOT NULL,
    sender_name character varying NOT NULL,
    subject character varying NOT NULL,
    category character varying NOT NULL,
    event character varying NOT NULL,
    source_type character varying,
    source_id bigint,
    idempotency_key character varying NOT NULL,
    status character varying DEFAULT 'pending'::character varying NOT NULL,
    attempts integer DEFAULT 0 NOT NULL,
    provider character varying DEFAULT 'mailtrap'::character varying NOT NULL,
    provider_message_id character varying,
    error_message character varying,
    queued_at timestamp(6) without time zone,
    sent_at timestamp(6) without time zone,
    delivered_at timestamp(6) without time zone,
    failed_at timestamp(6) without time zone,
    last_event_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: email_deliveries_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.email_deliveries_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: email_deliveries_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.email_deliveries_id_seq OWNED BY public.email_deliveries.id;


--
-- Name: email_preferences; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.email_preferences (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    topics jsonb DEFAULT '{}'::jsonb NOT NULL,
    consented_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: email_preferences_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.email_preferences_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: email_preferences_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.email_preferences_id_seq OWNED BY public.email_preferences.id;


--
-- Name: email_request_limits; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.email_request_limits (
    id bigint NOT NULL,
    digest character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: email_request_limits_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.email_request_limits_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: email_request_limits_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.email_request_limits_id_seq OWNED BY public.email_request_limits.id;


--
-- Name: email_webhook_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.email_webhook_events (
    id bigint NOT NULL,
    event_id character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    email_delivery_id bigint,
    event_type character varying,
    provider_message_id character varying,
    occurred_at timestamp(6) without time zone,
    processed_at timestamp(6) without time zone
);


--
-- Name: email_webhook_events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.email_webhook_events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: email_webhook_events_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.email_webhook_events_id_seq OWNED BY public.email_webhook_events.id;


--
-- Name: event_agenda_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_agenda_items (
    id bigint NOT NULL,
    event_id bigint NOT NULL,
    title character varying NOT NULL,
    description text,
    starts_at timestamp(6) without time zone NOT NULL,
    ends_at timestamp(6) without time zone NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: event_agenda_items_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.event_agenda_items_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: event_agenda_items_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.event_agenda_items_id_seq OWNED BY public.event_agenda_items.id;


--
-- Name: event_feedbacks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_feedbacks (
    id bigint NOT NULL,
    event_id bigint NOT NULL,
    user_id bigint NOT NULL,
    rating integer NOT NULL,
    comment text,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: event_feedbacks_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.event_feedbacks_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: event_feedbacks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.event_feedbacks_id_seq OWNED BY public.event_feedbacks.id;


--
-- Name: event_materials; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_materials (
    id bigint NOT NULL,
    event_id bigint NOT NULL,
    title character varying NOT NULL,
    description text,
    url character varying,
    is_active boolean DEFAULT true NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: event_materials_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.event_materials_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: event_materials_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.event_materials_id_seq OWNED BY public.event_materials.id;


--
-- Name: event_registrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_registrations (
    id bigint NOT NULL,
    event_id bigint NOT NULL,
    user_id integer NOT NULL,
    status character varying DEFAULT 'registered'::character varying NOT NULL,
    attended_at timestamp(6) without time zone,
    reminder_minutes integer DEFAULT 15 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    attendance_status character varying DEFAULT 'unrecorded'::character varying NOT NULL
);


--
-- Name: event_registrations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.event_registrations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: event_registrations_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.event_registrations_id_seq OWNED BY public.event_registrations.id;


--
-- Name: event_speakers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_speakers (
    id bigint NOT NULL,
    event_id bigint NOT NULL,
    name character varying NOT NULL,
    title character varying,
    bio text,
    avatar_url character varying,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    role character varying DEFAULT 'Speaker'::character varying NOT NULL
);


--
-- Name: event_speakers_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.event_speakers_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: event_speakers_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.event_speakers_id_seq OWNED BY public.event_speakers.id;


--
-- Name: event_suggestions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_suggestions (
    id bigint NOT NULL,
    user_id integer NOT NULL,
    title character varying(160) NOT NULL,
    description text NOT NULL,
    category character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: event_suggestions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.event_suggestions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: event_suggestions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.event_suggestions_id_seq OWNED BY public.event_suggestions.id;


--
-- Name: events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.events (
    id bigint NOT NULL,
    organizer_id integer NOT NULL,
    title character varying(160) NOT NULL,
    description text NOT NULL,
    category character varying NOT NULL,
    starts_at timestamp(6) without time zone NOT NULL,
    ends_at timestamp(6) without time zone NOT NULL,
    location character varying(200) NOT NULL,
    meeting_url character varying(2048),
    capacity integer,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    platform_program_id bigint,
    event_type character varying DEFAULT 'other'::character varying NOT NULL,
    status character varying DEFAULT 'published'::character varying NOT NULL,
    format character varying DEFAULT 'on_site'::character varying NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    deleted_at timestamp(6) without time zone,
    target_audiences jsonb DEFAULT '[]'::jsonb NOT NULL,
    public_featured boolean DEFAULT false NOT NULL,
    public_recording_url character varying(2048),
    public_details jsonb DEFAULT '{}'::jsonb NOT NULL
);


--
-- Name: events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: events_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.events_id_seq OWNED BY public.events.id;


--
-- Name: goal_attachments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.goal_attachments (
    id bigint NOT NULL,
    mentee_goal_id bigint,
    mentor_goal_id bigint,
    program_goal_id bigint,
    author_id bigint,
    author_name character varying NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    title character varying NOT NULL,
    url character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT goal_attachments_one_goal CHECK ((num_nonnulls(mentee_goal_id, mentor_goal_id, program_goal_id) = 1))
);


--
-- Name: goal_attachments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.goal_attachments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: goal_attachments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.goal_attachments_id_seq OWNED BY public.goal_attachments.id;


--
-- Name: goal_milestones; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.goal_milestones (
    id bigint NOT NULL,
    mentee_goal_id bigint,
    title character varying(200) NOT NULL,
    target_date date,
    completed boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    mentor_goal_id bigint,
    program_goal_id bigint,
    lock_version integer DEFAULT 0 NOT NULL,
    CONSTRAINT goal_milestones_one_goal CHECK ((num_nonnulls(mentee_goal_id, mentor_goal_id, program_goal_id) = 1))
);


--
-- Name: goal_milestones_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.goal_milestones_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: goal_milestones_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.goal_milestones_id_seq OWNED BY public.goal_milestones.id;


--
-- Name: goal_progress_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.goal_progress_events (
    id bigint NOT NULL,
    mentee_goal_id bigint,
    progress integer NOT NULL,
    note character varying(250) NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    mentor_goal_id bigint,
    program_goal_id bigint,
    actor_name character varying,
    CONSTRAINT goal_progress_events_one_goal CHECK ((num_nonnulls(mentee_goal_id, mentor_goal_id, program_goal_id) = 1))
);


--
-- Name: goal_progress_events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.goal_progress_events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: goal_progress_events_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.goal_progress_events_id_seq OWNED BY public.goal_progress_events.id;


--
-- Name: goal_updates; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.goal_updates (
    id bigint NOT NULL,
    mentee_goal_id bigint,
    mentor_goal_id bigint,
    program_goal_id bigint,
    author_id bigint,
    author_name character varying NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    body text NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT goal_updates_one_goal CHECK ((num_nonnulls(mentee_goal_id, mentor_goal_id, program_goal_id) = 1))
);


--
-- Name: goal_updates_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.goal_updates_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: goal_updates_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.goal_updates_id_seq OWNED BY public.goal_updates.id;


--
-- Name: inquiry_entries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.inquiry_entries (
    id bigint NOT NULL,
    public_inquiry_id bigint NOT NULL,
    author_id bigint,
    kind character varying NOT NULL,
    body text NOT NULL,
    client_nonce character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: inquiry_entries_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.inquiry_entries_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: inquiry_entries_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.inquiry_entries_id_seq OWNED BY public.inquiry_entries.id;


--
-- Name: integration_definitions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.integration_definitions (
    id bigint NOT NULL,
    provider_key character varying NOT NULL,
    name character varying NOT NULL,
    category character varying NOT NULL,
    label character varying NOT NULL,
    description text NOT NULL,
    docs_url character varying,
    fields jsonb DEFAULT '[]'::jsonb NOT NULL,
    updated_by_id bigint,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: integration_definitions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.integration_definitions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: integration_definitions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.integration_definitions_id_seq OWNED BY public.integration_definitions.id;


--
-- Name: integration_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.integration_logs (
    id bigint NOT NULL,
    provider_key character varying NOT NULL,
    action character varying NOT NULL,
    outcome character varying NOT NULL,
    message character varying NOT NULL,
    http_status integer,
    actor_id bigint,
    actor_name character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: integration_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.integration_logs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: integration_logs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.integration_logs_id_seq OWNED BY public.integration_logs.id;


--
-- Name: learning_certificates; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.learning_certificates (
    id bigint NOT NULL,
    learning_enrollment_id bigint NOT NULL,
    identifier character varying NOT NULL,
    issued_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: learning_certificates_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.learning_certificates_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: learning_certificates_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.learning_certificates_id_seq OWNED BY public.learning_certificates.id;


--
-- Name: learning_enrollments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.learning_enrollments (
    id bigint NOT NULL,
    user_id integer NOT NULL,
    course_key character varying NOT NULL,
    completed_lesson_ids jsonb DEFAULT '[]'::jsonb NOT NULL,
    activity_dates jsonb DEFAULT '[]'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: learning_enrollments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.learning_enrollments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: learning_enrollments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.learning_enrollments_id_seq OWNED BY public.learning_enrollments.id;


--
-- Name: learning_lesson_completions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.learning_lesson_completions (
    id bigint NOT NULL,
    learning_enrollment_id bigint NOT NULL,
    lesson_key character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: learning_lesson_completions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.learning_lesson_completions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: learning_lesson_completions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.learning_lesson_completions_id_seq OWNED BY public.learning_lesson_completions.id;


--
-- Name: mentee_goals; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.mentee_goals (
    id bigint NOT NULL,
    user_id integer NOT NULL,
    title character varying(200) NOT NULL,
    completed boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    description text,
    progress integer DEFAULT 0 NOT NULL,
    target_date date,
    icon character varying DEFAULT 'target'::character varying NOT NULL,
    platform_program_id bigint,
    category character varying DEFAULT 'learning'::character varying NOT NULL,
    tracking_status character varying DEFAULT 'in_progress'::character varying NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    archived_at timestamp(6) without time zone,
    priority character varying DEFAULT 'medium'::character varying NOT NULL,
    completed_at timestamp(6) without time zone,
    CONSTRAINT mentee_goal_progress_range CHECK (((progress >= 0) AND (progress <= 100)))
);


--
-- Name: mentee_goals_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.mentee_goals_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: mentee_goals_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.mentee_goals_id_seq OWNED BY public.mentee_goals.id;


--
-- Name: mentee_profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.mentee_profiles (
    id bigint NOT NULL,
    user_id integer NOT NULL,
    school character varying(150),
    grade character varying(50),
    location character varying(150),
    bio text,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    vision text,
    management_status character varying DEFAULT 'active'::character varying NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    assigned_mentor_id bigint,
    primary_program_id bigint,
    education character varying(200),
    interests jsonb DEFAULT '[]'::jsonb NOT NULL,
    CONSTRAINT mentee_management_status CHECK (((management_status)::text = ANY (ARRAY[('active'::character varying)::text, ('inactive'::character varying)::text, ('graduated'::character varying)::text, ('suspended'::character varying)::text])))
);


--
-- Name: mentee_profiles_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.mentee_profiles_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: mentee_profiles_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.mentee_profiles_id_seq OWNED BY public.mentee_profiles.id;


--
-- Name: mentor_applications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.mentor_applications (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    status character varying DEFAULT 'draft'::character varying NOT NULL,
    headline character varying DEFAULT ''::character varying NOT NULL,
    background text DEFAULT ''::text NOT NULL,
    expertise text DEFAULT ''::text NOT NULL,
    years_of_experience integer DEFAULT 0 NOT NULL,
    motivation text DEFAULT ''::text NOT NULL,
    references_text text DEFAULT ''::text NOT NULL,
    conduct_accepted boolean DEFAULT false NOT NULL,
    safeguarding_accepted boolean DEFAULT false NOT NULL,
    policy_version character varying,
    submitted_at timestamp(6) without time zone,
    consented_at timestamp(6) without time zone,
    reviewed_by_id bigint,
    reviewed_at timestamp(6) without time zone,
    review_note text DEFAULT ''::text NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    form_version integer DEFAULT 1 NOT NULL,
    full_name character varying DEFAULT ''::character varying NOT NULL,
    contact_email character varying DEFAULT ''::character varying NOT NULL,
    phone_number character varying DEFAULT ''::character varying NOT NULL,
    location character varying DEFAULT ''::character varying NOT NULL,
    gender character varying DEFAULT ''::character varying NOT NULL,
    date_of_birth date,
    highest_qualification character varying DEFAULT ''::character varying NOT NULL,
    organization character varying DEFAULT ''::character varying NOT NULL,
    experience_range character varying DEFAULT ''::character varying NOT NULL,
    expertise_tags jsonb DEFAULT '[]'::jsonb NOT NULL,
    target_learners jsonb DEFAULT '[]'::jsonb NOT NULL,
    terms_accepted boolean DEFAULT false NOT NULL
);


--
-- Name: mentor_applications_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.mentor_applications_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: mentor_applications_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.mentor_applications_id_seq OWNED BY public.mentor_applications.id;


--
-- Name: mentor_bookmarks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.mentor_bookmarks (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    mentor_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: mentor_bookmarks_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.mentor_bookmarks_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: mentor_bookmarks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.mentor_bookmarks_id_seq OWNED BY public.mentor_bookmarks.id;


--
-- Name: mentor_goals; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.mentor_goals (
    id bigint NOT NULL,
    user_id integer NOT NULL,
    title character varying(200) NOT NULL,
    completed boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    platform_program_id bigint,
    category character varying DEFAULT 'learning'::character varying NOT NULL,
    tracking_status character varying DEFAULT 'in_progress'::character varying NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    archived_at timestamp(6) without time zone,
    description text,
    progress integer DEFAULT 0 NOT NULL,
    target_date date,
    icon character varying DEFAULT 'target'::character varying NOT NULL,
    priority character varying DEFAULT 'medium'::character varying NOT NULL,
    completed_at timestamp(6) without time zone,
    CONSTRAINT mentor_goals_progress_range CHECK (((progress >= 0) AND (progress <= 100)))
);


--
-- Name: mentor_goals_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.mentor_goals_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: mentor_goals_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.mentor_goals_id_seq OWNED BY public.mentor_goals.id;


--
-- Name: mentor_profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.mentor_profiles (
    id integer NOT NULL,
    user_id integer NOT NULL,
    title character varying(150),
    years_of_experience integer DEFAULT 0 NOT NULL,
    languages jsonb DEFAULT '[]'::jsonb NOT NULL,
    education jsonb DEFAULT '[]'::jsonb NOT NULL,
    experience jsonb DEFAULT '[]'::jsonb NOT NULL,
    hourly_rate numeric(10,2),
    accepting_bookings boolean DEFAULT true NOT NULL,
    is_verified boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    bio text,
    currency character varying(3) DEFAULT 'USD'::character varying NOT NULL,
    timezone character varying(64) DEFAULT 'UTC'::character varying NOT NULL,
    is_published boolean DEFAULT true NOT NULL,
    industry character varying(100),
    mentorship_formats jsonb DEFAULT '["online"]'::jsonb NOT NULL,
    management_status character varying DEFAULT 'active'::character varying NOT NULL,
    CONSTRAINT mentor_management_status_valid CHECK (((management_status)::text = ANY ((ARRAY['active'::character varying, 'inactive'::character varying, 'suspended'::character varying])::text[])))
);


--
-- Name: mentor_profiles_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.mentor_profiles_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: mentor_profiles_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.mentor_profiles_id_seq OWNED BY public.mentor_profiles.id;


--
-- Name: mentor_skills; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.mentor_skills (
    id integer NOT NULL,
    mentor_profile_id integer NOT NULL,
    skill_id integer NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: mentor_skills_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.mentor_skills_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: mentor_skills_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.mentor_skills_id_seq OWNED BY public.mentor_skills.id;


--
-- Name: mentorship_resources; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.mentorship_resources (
    id bigint NOT NULL,
    user_id integer NOT NULL,
    title character varying(200) NOT NULL,
    url character varying(2000) NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: mentorship_resources_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.mentorship_resources_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: mentorship_resources_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.mentorship_resources_id_seq OWNED BY public.mentorship_resources.id;


--
-- Name: message_broadcasts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.message_broadcasts (
    id bigint NOT NULL,
    sender_id bigint NOT NULL,
    client_nonce character varying(100) NOT NULL,
    title character varying(150),
    content text NOT NULL,
    recipient_ids jsonb DEFAULT '[]'::jsonb NOT NULL,
    conversation_ids jsonb DEFAULT '[]'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: message_broadcasts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.message_broadcasts_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: message_broadcasts_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.message_broadcasts_id_seq OWNED BY public.message_broadcasts.id;


--
-- Name: messaging_blocks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.messaging_blocks (
    id bigint NOT NULL,
    blocker_id bigint NOT NULL,
    blocked_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: messaging_blocks_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.messaging_blocks_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: messaging_blocks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.messaging_blocks_id_seq OWNED BY public.messaging_blocks.id;


--
-- Name: messaging_preferences; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.messaging_preferences (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    notify_messages boolean DEFAULT true NOT NULL,
    send_read_receipts boolean DEFAULT true NOT NULL,
    enter_to_send boolean DEFAULT true NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: messaging_preferences_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.messaging_preferences_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: messaging_preferences_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.messaging_preferences_id_seq OWNED BY public.messaging_preferences.id;


--
-- Name: notification_preferences; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notification_preferences (
    id bigint NOT NULL,
    user_id integer NOT NULL,
    mentorship boolean DEFAULT true NOT NULL,
    learning boolean DEFAULT true NOT NULL,
    events boolean DEFAULT true NOT NULL,
    goals boolean DEFAULT true NOT NULL,
    platform boolean DEFAULT true NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: notification_preferences_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.notification_preferences_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: notification_preferences_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.notification_preferences_id_seq OWNED BY public.notification_preferences.id;


--
-- Name: notifications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notifications (
    id integer NOT NULL,
    title character varying,
    message character varying,
    read boolean DEFAULT false,
    user_id integer,
    category character varying DEFAULT 'system'::character varying NOT NULL,
    topic character varying DEFAULT 'platform'::character varying NOT NULL,
    icon character varying DEFAULT 'bell'::character varying NOT NULL,
    href character varying DEFAULT '/notifications'::character varying NOT NULL,
    source_key character varying,
    created_at timestamp(6) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp(6) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: notifications_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.notifications_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: notifications_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.notifications_id_seq OWNED BY public.notifications.id;


--
-- Name: platform_integrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.platform_integrations (
    id bigint NOT NULL,
    provider_key character varying NOT NULL,
    environment character varying DEFAULT 'live'::character varying NOT NULL,
    encrypted_credentials text,
    paused boolean DEFAULT false NOT NULL,
    verified boolean DEFAULT false NOT NULL,
    last_attempt_at timestamp(6) without time zone,
    last_checked_at timestamp(6) without time zone,
    last_message character varying,
    last_http_status integer,
    updated_by_id bigint,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: platform_integrations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.platform_integrations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: platform_integrations_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.platform_integrations_id_seq OWNED BY public.platform_integrations.id;


--
-- Name: platform_programs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.platform_programs (
    id bigint NOT NULL,
    title character varying(150) NOT NULL,
    description text DEFAULT ''::text NOT NULL,
    status character varying DEFAULT 'active'::character varying NOT NULL,
    starts_on date,
    ends_on date,
    created_by_id bigint,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    category_id bigint,
    icon character varying DEFAULT 'graduation'::character varying NOT NULL,
    capacity integer,
    objectives jsonb DEFAULT '[]'::jsonb NOT NULL,
    target_audience character varying(500),
    delivery_mode character varying DEFAULT 'hybrid'::character varying NOT NULL,
    registration_starts_on date,
    registration_ends_on date,
    evaluation_starts_on date,
    evaluation_ends_on date,
    audience_stages jsonb DEFAULT '[]'::jsonb NOT NULL,
    themes jsonb DEFAULT '[]'::jsonb NOT NULL,
    featured boolean DEFAULT false NOT NULL,
    public_details jsonb DEFAULT '{}'::jsonb NOT NULL,
    CONSTRAINT program_positive_capacity CHECK (((capacity IS NULL) OR (capacity > 0)))
);


--
-- Name: platform_programs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.platform_programs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: platform_programs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.platform_programs_id_seq OWNED BY public.platform_programs.id;


--
-- Name: platform_resource_accesses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.platform_resource_accesses (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    platform_resource_id bigint NOT NULL,
    kind character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT resource_access_kind CHECK (((kind)::text = ANY (ARRAY[('download'::character varying)::text, ('link'::character varying)::text, ('view'::character varying)::text])))
);


--
-- Name: platform_resource_accesses_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.platform_resource_accesses_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: platform_resource_accesses_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.platform_resource_accesses_id_seq OWNED BY public.platform_resource_accesses.id;


--
-- Name: platform_resources; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.platform_resources (
    id bigint NOT NULL,
    title character varying(200) NOT NULL,
    description text DEFAULT ''::text NOT NULL,
    url character varying(2048),
    published boolean DEFAULT true NOT NULL,
    platform_program_id bigint,
    created_by_id bigint,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    resource_type character varying DEFAULT 'link'::character varying NOT NULL,
    archived boolean DEFAULT false NOT NULL,
    tags jsonb DEFAULT '[]'::jsonb NOT NULL,
    language character varying DEFAULT 'en'::character varying NOT NULL,
    target_audience character varying(500),
    module_name character varying(200),
    "position" integer,
    required boolean DEFAULT false NOT NULL,
    awards character varying(500),
    duration_seconds integer,
    visibility character varying DEFAULT 'platform'::character varying NOT NULL,
    published_at timestamp(6) without time zone,
    deleted_at timestamp(6) without time zone,
    library_details jsonb DEFAULT '{}'::jsonb NOT NULL,
    page_details jsonb DEFAULT '{}'::jsonb NOT NULL
);


--
-- Name: platform_resources_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.platform_resources_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: platform_resources_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.platform_resources_id_seq OWNED BY public.platform_resources.id;


--
-- Name: profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.profiles (
    id integer NOT NULL,
    phone_number character varying(20) NOT NULL,
    gender character varying(10) NOT NULL,
    birth_date date NOT NULL,
    address character varying(255) NOT NULL,
    city character varying(100) NOT NULL,
    country character varying(100) NOT NULL,
    profile_picture character varying(255),
    bio text,
    user_id integer NOT NULL,
    created_at timestamp(6) without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp(6) without time zone
);


--
-- Name: profiles_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.profiles_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: profiles_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.profiles_id_seq OWNED BY public.profiles.id;


--
-- Name: program_goals; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.program_goals (
    id bigint NOT NULL,
    platform_program_id bigint NOT NULL,
    title character varying(200) NOT NULL,
    description text,
    progress integer DEFAULT 0 NOT NULL,
    completed boolean DEFAULT false NOT NULL,
    target_date date,
    icon character varying DEFAULT 'target'::character varying NOT NULL,
    category character varying DEFAULT 'learning'::character varying NOT NULL,
    tracking_status character varying DEFAULT 'in_progress'::character varying NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    archived_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    priority character varying DEFAULT 'medium'::character varying NOT NULL,
    completed_at timestamp(6) without time zone,
    CONSTRAINT program_goals_progress_range CHECK (((progress >= 0) AND (progress <= 100)))
);


--
-- Name: program_goals_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.program_goals_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: program_goals_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.program_goals_id_seq OWNED BY public.program_goals.id;


--
-- Name: program_memberships; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.program_memberships (
    id bigint NOT NULL,
    platform_program_id bigint NOT NULL,
    user_id bigint NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    progress integer DEFAULT 0 NOT NULL,
    completed_at timestamp(6) without time zone,
    lock_version integer DEFAULT 0 NOT NULL,
    CONSTRAINT program_membership_progress CHECK (((progress >= 0) AND (progress <= 100)))
);


--
-- Name: program_memberships_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.program_memberships_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: program_memberships_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.program_memberships_id_seq OWNED BY public.program_memberships.id;


--
-- Name: program_mentor_assignments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.program_mentor_assignments (
    id bigint NOT NULL,
    platform_program_id bigint NOT NULL,
    user_id bigint NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: program_mentor_assignments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.program_mentor_assignments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: program_mentor_assignments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.program_mentor_assignments_id_seq OWNED BY public.program_mentor_assignments.id;


--
-- Name: public_inquiries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.public_inquiries (
    id bigint NOT NULL,
    reference character varying NOT NULL,
    name character varying(150) NOT NULL,
    email character varying(254) NOT NULL,
    subject character varying(150) NOT NULL,
    category character varying NOT NULL,
    message text NOT NULL,
    ip_digest character varying NOT NULL,
    reviewed boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    event_details jsonb DEFAULT '{}'::jsonb NOT NULL,
    submission_key character varying,
    requester_id integer,
    reviewer_id integer,
    event_id bigint,
    status character varying DEFAULT 'pending'::character varying NOT NULL,
    review_note text DEFAULT ''::text NOT NULL,
    reviewed_at timestamp(6) without time zone,
    lock_version integer DEFAULT 0 NOT NULL,
    partnership_details jsonb DEFAULT '{}'::jsonb NOT NULL,
    program_details jsonb DEFAULT '{}'::jsonb NOT NULL,
    phone_number character varying(32) DEFAULT ''::character varying NOT NULL,
    workflow_status character varying DEFAULT 'open'::character varying NOT NULL,
    priority character varying DEFAULT 'medium'::character varying NOT NULL,
    assignee_id bigint,
    resolved_at timestamp(6) without time zone,
    safeguarding_flag boolean DEFAULT false NOT NULL,
    safeguarding_reviewed boolean DEFAULT false NOT NULL,
    CONSTRAINT public_inquiries_status CHECK (((status)::text = ANY (ARRAY[('pending'::character varying)::text, ('approved'::character varying)::text, ('rejected'::character varying)::text, ('changes_requested'::character varying)::text])))
);


--
-- Name: public_inquiries_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.public_inquiries_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: public_inquiries_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.public_inquiries_id_seq OWNED BY public.public_inquiries.id;


--
-- Name: refresh_tokens; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.refresh_tokens (
    id integer NOT NULL,
    token text NOT NULL,
    user_id integer NOT NULL,
    created_at timestamp(6) without time zone DEFAULT CURRENT_TIMESTAMP,
    expires_at timestamp(6) without time zone NOT NULL,
    revoked boolean DEFAULT false
);


--
-- Name: refresh_tokens_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.refresh_tokens_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: refresh_tokens_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.refresh_tokens_id_seq OWNED BY public.refresh_tokens.id;


--
-- Name: report_runs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.report_runs (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    report_schedule_id bigint,
    name character varying NOT NULL,
    kind character varying NOT NULL,
    filters jsonb DEFAULT '{}'::jsonb NOT NULL,
    columns jsonb DEFAULT '[]'::jsonb NOT NULL,
    status character varying DEFAULT 'running'::character varying NOT NULL,
    row_count integer,
    error character varying(500),
    scheduled_for timestamp(6) without time zone,
    finished_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: report_runs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.report_runs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: report_runs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.report_runs_id_seq OWNED BY public.report_runs.id;


--
-- Name: report_schedules; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.report_schedules (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    name character varying(150) NOT NULL,
    kind character varying NOT NULL,
    columns jsonb DEFAULT '[]'::jsonb NOT NULL,
    filters jsonb DEFAULT '{"period": "30"}'::jsonb NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    frequency character varying DEFAULT 'weekly'::character varying NOT NULL,
    timezone character varying NOT NULL,
    hour integer DEFAULT 8 NOT NULL,
    minute integer DEFAULT 0 NOT NULL,
    weekday integer DEFAULT 1 NOT NULL,
    month_day integer DEFAULT 1 NOT NULL,
    active boolean DEFAULT true NOT NULL,
    next_run_at timestamp(6) without time zone NOT NULL,
    last_run_at timestamp(6) without time zone,
    last_status character varying,
    last_error character varying(500),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: report_schedules_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.report_schedules_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: report_schedules_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.report_schedules_id_seq OWNED BY public.report_schedules.id;


--
-- Name: resource_bookmarks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.resource_bookmarks (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    platform_resource_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: resource_bookmarks_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.resource_bookmarks_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: resource_bookmarks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.resource_bookmarks_id_seq OWNED BY public.resource_bookmarks.id;


--
-- Name: resource_comments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.resource_comments (
    id bigint NOT NULL,
    platform_resource_id bigint NOT NULL,
    user_id bigint NOT NULL,
    display_name character varying NOT NULL,
    body text NOT NULL,
    status character varying DEFAULT 'pending'::character varying NOT NULL,
    submission_key character varying NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    reviewed_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT resource_comment_status CHECK (((status)::text = ANY (ARRAY[('pending'::character varying)::text, ('approved'::character varying)::text, ('rejected'::character varying)::text])))
);


--
-- Name: resource_comments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.resource_comments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: resource_comments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.resource_comments_id_seq OWNED BY public.resource_comments.id;


--
-- Name: resource_contents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.resource_contents (
    id bigint NOT NULL,
    platform_resource_id bigint NOT NULL,
    title character varying(200) NOT NULL,
    body text,
    url character varying(2048),
    "position" integer DEFAULT 1 NOT NULL,
    start_seconds integer,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    public_listing boolean DEFAULT false NOT NULL
);


--
-- Name: resource_contents_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.resource_contents_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: resource_contents_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.resource_contents_id_seq OWNED BY public.resource_contents.id;


--
-- Name: resource_feedbacks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.resource_feedbacks (
    id bigint NOT NULL,
    platform_resource_id bigint NOT NULL,
    user_id bigint NOT NULL,
    rating integer NOT NULL,
    comment text NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT resource_feedback_rating_range CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- Name: resource_feedbacks_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.resource_feedbacks_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: resource_feedbacks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.resource_feedbacks_id_seq OWNED BY public.resource_feedbacks.id;


--
-- Name: resource_program_shares; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.resource_program_shares (
    id bigint NOT NULL,
    platform_resource_id bigint NOT NULL,
    platform_program_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: resource_program_shares_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.resource_program_shares_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: resource_program_shares_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.resource_program_shares_id_seq OWNED BY public.resource_program_shares.id;


--
-- Name: resource_progresses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.resource_progresses (
    id bigint NOT NULL,
    platform_resource_id bigint NOT NULL,
    user_id bigint NOT NULL,
    percent integer DEFAULT 0 NOT NULL,
    completed_at timestamp(6) without time zone,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT resource_progress_range CHECK (((percent >= 0) AND (percent <= 100)))
);


--
-- Name: resource_progresses_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.resource_progresses_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: resource_progresses_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.resource_progresses_id_seq OWNED BY public.resource_progresses.id;


--
-- Name: resource_versions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.resource_versions (
    id bigint NOT NULL,
    platform_resource_id bigint NOT NULL,
    actor_id bigint,
    actor_name character varying NOT NULL,
    number integer NOT NULL,
    snapshot jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: resource_versions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.resource_versions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: resource_versions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.resource_versions_id_seq OWNED BY public.resource_versions.id;


--
-- Name: reviews; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.reviews (
    id integer NOT NULL,
    booking_id integer NOT NULL,
    service_id integer NOT NULL,
    mentor_id integer NOT NULL,
    mentee_id integer NOT NULL,
    rating integer NOT NULL,
    comment text NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: reviews_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.reviews_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: reviews_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.reviews_id_seq OWNED BY public.reviews.id;


--
-- Name: roles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.roles (
    id integer NOT NULL,
    name character varying(50) NOT NULL,
    description character varying(300) DEFAULT ''::character varying NOT NULL,
    permissions jsonb,
    lock_version integer DEFAULT 0 NOT NULL
);


--
-- Name: roles_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.roles_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: roles_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.roles_id_seq OWNED BY public.roles.id;


--
-- Name: saved_reports; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.saved_reports (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    name character varying(150) NOT NULL,
    kind character varying NOT NULL,
    columns jsonb DEFAULT '[]'::jsonb NOT NULL,
    filters jsonb DEFAULT '{"period": "30"}'::jsonb NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: saved_reports_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.saved_reports_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: saved_reports_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.saved_reports_id_seq OWNED BY public.saved_reports.id;


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
);


--
-- Name: services; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.services (
    id integer NOT NULL,
    mentor_id integer NOT NULL,
    category_id integer NOT NULL,
    title character varying(100) NOT NULL,
    description text NOT NULL,
    price numeric(10,2) NOT NULL,
    duration integer NOT NULL,
    tags jsonb DEFAULT '[]'::jsonb NOT NULL,
    image_url character varying(255),
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: services_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.services_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: services_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.services_id_seq OWNED BY public.services.id;


--
-- Name: session_asset_accesses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.session_asset_accesses (
    id bigint NOT NULL,
    session_asset_id bigint NOT NULL,
    user_id bigint,
    kind character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: session_asset_accesses_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.session_asset_accesses_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: session_asset_accesses_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.session_asset_accesses_id_seq OWNED BY public.session_asset_accesses.id;


--
-- Name: session_assets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.session_assets (
    id bigint NOT NULL,
    booking_id bigint NOT NULL,
    kind character varying NOT NULL,
    title character varying(200) NOT NULL,
    description text,
    url character varying(2048),
    is_active boolean DEFAULT true NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: session_assets_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.session_assets_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: session_assets_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.session_assets_id_seq OWNED BY public.session_assets.id;


--
-- Name: session_feedbacks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.session_feedbacks (
    id bigint NOT NULL,
    booking_id bigint NOT NULL,
    user_id bigint NOT NULL,
    rating integer NOT NULL,
    comment text NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT session_feedback_rating_range CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- Name: session_feedbacks_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.session_feedbacks_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: session_feedbacks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.session_feedbacks_id_seq OWNED BY public.session_feedbacks.id;


--
-- Name: session_notes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.session_notes (
    id bigint NOT NULL,
    booking_id bigint NOT NULL,
    author_id bigint,
    author_name character varying NOT NULL,
    body text NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: session_notes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.session_notes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: session_notes_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.session_notes_id_seq OWNED BY public.session_notes.id;


--
-- Name: skills; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.skills (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: skills_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.skills_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: skills_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.skills_id_seq OWNED BY public.skills.id;


--
-- Name: solid_queue_batch_executions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_batch_executions (
    id bigint NOT NULL,
    job_id bigint NOT NULL,
    batch_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: solid_queue_batch_executions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_batch_executions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_batch_executions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_batch_executions_id_seq OWNED BY public.solid_queue_batch_executions.id;


--
-- Name: solid_queue_batches; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_batches (
    id bigint NOT NULL,
    active_job_batch_id character varying,
    description character varying,
    on_finish text,
    on_success text,
    on_failure text,
    metadata text,
    total_jobs integer DEFAULT 0 NOT NULL,
    completed_jobs integer DEFAULT 0 NOT NULL,
    failed_jobs integer DEFAULT 0 NOT NULL,
    enqueued_at timestamp(6) without time zone,
    finished_at timestamp(6) without time zone,
    failed_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: solid_queue_batches_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_batches_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_batches_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_batches_id_seq OWNED BY public.solid_queue_batches.id;


--
-- Name: solid_queue_blocked_executions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_blocked_executions (
    id bigint NOT NULL,
    job_id bigint NOT NULL,
    queue_name character varying NOT NULL,
    priority integer DEFAULT 0 NOT NULL,
    concurrency_key character varying NOT NULL,
    expires_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: solid_queue_blocked_executions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_blocked_executions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_blocked_executions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_blocked_executions_id_seq OWNED BY public.solid_queue_blocked_executions.id;


--
-- Name: solid_queue_claimed_executions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_claimed_executions (
    id bigint NOT NULL,
    job_id bigint NOT NULL,
    process_id bigint,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: solid_queue_claimed_executions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_claimed_executions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_claimed_executions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_claimed_executions_id_seq OWNED BY public.solid_queue_claimed_executions.id;


--
-- Name: solid_queue_failed_executions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_failed_executions (
    id bigint NOT NULL,
    job_id bigint NOT NULL,
    error text,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: solid_queue_failed_executions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_failed_executions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_failed_executions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_failed_executions_id_seq OWNED BY public.solid_queue_failed_executions.id;


--
-- Name: solid_queue_jobs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_jobs (
    id bigint NOT NULL,
    queue_name character varying NOT NULL,
    class_name character varying NOT NULL,
    arguments text,
    priority integer DEFAULT 0 NOT NULL,
    active_job_id character varying,
    scheduled_at timestamp(6) without time zone,
    finished_at timestamp(6) without time zone,
    concurrency_key character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    batch_id bigint
);


--
-- Name: solid_queue_jobs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_jobs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_jobs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_jobs_id_seq OWNED BY public.solid_queue_jobs.id;


--
-- Name: solid_queue_pauses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_pauses (
    id bigint NOT NULL,
    queue_name character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: solid_queue_pauses_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_pauses_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_pauses_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_pauses_id_seq OWNED BY public.solid_queue_pauses.id;


--
-- Name: solid_queue_processes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_processes (
    id bigint NOT NULL,
    kind character varying NOT NULL,
    last_heartbeat_at timestamp(6) without time zone NOT NULL,
    supervisor_id bigint,
    pid integer NOT NULL,
    hostname character varying,
    metadata text,
    created_at timestamp(6) without time zone NOT NULL,
    name character varying NOT NULL
);


--
-- Name: solid_queue_processes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_processes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_processes_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_processes_id_seq OWNED BY public.solid_queue_processes.id;


--
-- Name: solid_queue_ready_executions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_ready_executions (
    id bigint NOT NULL,
    job_id bigint NOT NULL,
    queue_name character varying NOT NULL,
    priority integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: solid_queue_ready_executions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_ready_executions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_ready_executions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_ready_executions_id_seq OWNED BY public.solid_queue_ready_executions.id;


--
-- Name: solid_queue_recurring_executions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_recurring_executions (
    id bigint NOT NULL,
    job_id bigint NOT NULL,
    task_key character varying NOT NULL,
    run_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: solid_queue_recurring_executions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_recurring_executions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_recurring_executions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_recurring_executions_id_seq OWNED BY public.solid_queue_recurring_executions.id;


--
-- Name: solid_queue_recurring_tasks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_recurring_tasks (
    id bigint NOT NULL,
    key character varying NOT NULL,
    schedule character varying NOT NULL,
    command character varying(2048),
    class_name character varying,
    arguments text,
    queue_name character varying,
    priority integer DEFAULT 0,
    static boolean DEFAULT true NOT NULL,
    description text,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: solid_queue_recurring_tasks_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_recurring_tasks_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_recurring_tasks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_recurring_tasks_id_seq OWNED BY public.solid_queue_recurring_tasks.id;


--
-- Name: solid_queue_scheduled_executions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_scheduled_executions (
    id bigint NOT NULL,
    job_id bigint NOT NULL,
    queue_name character varying NOT NULL,
    priority integer DEFAULT 0 NOT NULL,
    scheduled_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: solid_queue_scheduled_executions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_scheduled_executions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_scheduled_executions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_scheduled_executions_id_seq OWNED BY public.solid_queue_scheduled_executions.id;


--
-- Name: solid_queue_semaphores; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solid_queue_semaphores (
    id bigint NOT NULL,
    key character varying NOT NULL,
    value integer DEFAULT 1 NOT NULL,
    expires_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: solid_queue_semaphores_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solid_queue_semaphores_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solid_queue_semaphores_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solid_queue_semaphores_id_seq OWNED BY public.solid_queue_semaphores.id;


--
-- Name: system_setting_audits; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.system_setting_audits (
    id bigint NOT NULL,
    actor_id bigint,
    actor_name character varying NOT NULL,
    action character varying NOT NULL,
    changeset jsonb DEFAULT '{}'::jsonb NOT NULL,
    revision integer NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: system_setting_audits_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.system_setting_audits_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: system_setting_audits_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.system_setting_audits_id_seq OWNED BY public.system_setting_audits.id;


--
-- Name: system_setting_snapshots; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.system_setting_snapshots (
    id bigint NOT NULL,
    created_by_id bigint,
    label character varying NOT NULL,
    "values" jsonb NOT NULL,
    checksum character varying NOT NULL,
    revision integer NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: system_setting_snapshots_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.system_setting_snapshots_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: system_setting_snapshots_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.system_setting_snapshots_id_seq OWNED BY public.system_setting_snapshots.id;


--
-- Name: system_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.system_settings (
    id bigint NOT NULL,
    key character varying DEFAULT 'platform'::character varying NOT NULL,
    "values" jsonb DEFAULT '{}'::jsonb NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    updated_by_id bigint,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    finance_config jsonb DEFAULT '{"grace_days": 0, "dispute_days": 7, "commission_bps": 1500, "payout_minimum": 25000, "pricing_maximum": 50000000, "pricing_minimum": 0}'::jsonb NOT NULL
);


--
-- Name: system_settings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.system_settings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: system_settings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.system_settings_id_seq OWNED BY public.system_settings.id;


--
-- Name: user_role_assignments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_role_assignments (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    role_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: user_role_assignments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.user_role_assignments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: user_role_assignments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.user_role_assignments_id_seq OWNED BY public.user_role_assignments.id;


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id integer NOT NULL,
    full_name character varying(100) NOT NULL,
    email character varying(100) NOT NULL,
    hashed_password character varying(128) NOT NULL,
    is_active boolean DEFAULT true,
    is_verified boolean DEFAULT false,
    role_id integer,
    created_at timestamp(6) without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp(6) without time zone,
    phone_number character varying,
    last_active_at timestamp(6) without time zone,
    auth_version integer DEFAULT 0 NOT NULL,
    affiliation character varying(150) DEFAULT ''::character varying NOT NULL,
    lock_version integer DEFAULT 0 NOT NULL,
    bio text,
    location character varying(150),
    website character varying(2048)
);


--
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.users_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.users_id_seq OWNED BY public.users.id;


--
-- Name: account_settings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.account_settings ALTER COLUMN id SET DEFAULT nextval('public.account_settings_id_seq'::regclass);


--
-- Name: achievement_awards id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_awards ALTER COLUMN id SET DEFAULT nextval('public.achievement_awards_id_seq'::regclass);


--
-- Name: achievement_criteria id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_criteria ALTER COLUMN id SET DEFAULT nextval('public.achievement_criteria_id_seq'::regclass);


--
-- Name: achievement_definitions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_definitions ALTER COLUMN id SET DEFAULT nextval('public.achievement_definitions_id_seq'::regclass);


--
-- Name: achievement_goal_links id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_goal_links ALTER COLUMN id SET DEFAULT nextval('public.achievement_goal_links_id_seq'::regclass);


--
-- Name: achievement_notes id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_notes ALTER COLUMN id SET DEFAULT nextval('public.achievement_notes_id_seq'::regclass);


--
-- Name: active_storage_attachments id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_attachments ALTER COLUMN id SET DEFAULT nextval('public.active_storage_attachments_id_seq'::regclass);


--
-- Name: active_storage_blobs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_blobs ALTER COLUMN id SET DEFAULT nextval('public.active_storage_blobs_id_seq'::regclass);


--
-- Name: active_storage_variant_records id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_variant_records ALTER COLUMN id SET DEFAULT nextval('public.active_storage_variant_records_id_seq'::regclass);


--
-- Name: administration_audits id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.administration_audits ALTER COLUMN id SET DEFAULT nextval('public.administration_audits_id_seq'::regclass);


--
-- Name: availability_slots id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.availability_slots ALTER COLUMN id SET DEFAULT nextval('public.availability_slots_id_seq'::regclass);


--
-- Name: billing_audit_logs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_audit_logs ALTER COLUMN id SET DEFAULT nextval('public.billing_audit_logs_id_seq'::regclass);


--
-- Name: billing_authorizations id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_authorizations ALTER COLUMN id SET DEFAULT nextval('public.billing_authorizations_id_seq'::regclass);


--
-- Name: billing_commission_rules id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_commission_rules ALTER COLUMN id SET DEFAULT nextval('public.billing_commission_rules_id_seq'::regclass);


--
-- Name: billing_documents id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_documents ALTER COLUMN id SET DEFAULT nextval('public.billing_documents_id_seq'::regclass);


--
-- Name: billing_earnings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_earnings ALTER COLUMN id SET DEFAULT nextval('public.billing_earnings_id_seq'::regclass);


--
-- Name: billing_gateway_events id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_gateway_events ALTER COLUMN id SET DEFAULT nextval('public.billing_gateway_events_id_seq'::regclass);


--
-- Name: billing_ledger_entries id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_ledger_entries ALTER COLUMN id SET DEFAULT nextval('public.billing_ledger_entries_id_seq'::regclass);


--
-- Name: billing_ledger_transactions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_ledger_transactions ALTER COLUMN id SET DEFAULT nextval('public.billing_ledger_transactions_id_seq'::regclass);


--
-- Name: billing_offerings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_offerings ALTER COLUMN id SET DEFAULT nextval('public.billing_offerings_id_seq'::regclass);


--
-- Name: billing_orders id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_orders ALTER COLUMN id SET DEFAULT nextval('public.billing_orders_id_seq'::regclass);


--
-- Name: billing_payment_attempts id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_payment_attempts ALTER COLUMN id SET DEFAULT nextval('public.billing_payment_attempts_id_seq'::regclass);


--
-- Name: billing_payout_methods id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_payout_methods ALTER COLUMN id SET DEFAULT nextval('public.billing_payout_methods_id_seq'::regclass);


--
-- Name: billing_plans id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_plans ALTER COLUMN id SET DEFAULT nextval('public.billing_plans_id_seq'::regclass);


--
-- Name: billing_prices id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_prices ALTER COLUMN id SET DEFAULT nextval('public.billing_prices_id_seq'::regclass);


--
-- Name: billing_requests id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_requests ALTER COLUMN id SET DEFAULT nextval('public.billing_requests_id_seq'::regclass);


--
-- Name: billing_subscriptions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_subscriptions ALTER COLUMN id SET DEFAULT nextval('public.billing_subscriptions_id_seq'::regclass);


--
-- Name: booking_participants id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_participants ALTER COLUMN id SET DEFAULT nextval('public.booking_participants_id_seq'::regclass);


--
-- Name: bookings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings ALTER COLUMN id SET DEFAULT nextval('public.bookings_id_seq'::regclass);


--
-- Name: categories id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categories ALTER COLUMN id SET DEFAULT nextval('public.categories_id_seq'::regclass);


--
-- Name: chat_messages id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.chat_messages ALTER COLUMN id SET DEFAULT nextval('public.chat_messages_id_seq'::regclass);


--
-- Name: conversation_memberships id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.conversation_memberships ALTER COLUMN id SET DEFAULT nextval('public.conversation_memberships_id_seq'::regclass);


--
-- Name: conversations id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.conversations ALTER COLUMN id SET DEFAULT nextval('public.conversations_id_seq'::regclass);


--
-- Name: email_deliveries id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_deliveries ALTER COLUMN id SET DEFAULT nextval('public.email_deliveries_id_seq'::regclass);


--
-- Name: email_preferences id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_preferences ALTER COLUMN id SET DEFAULT nextval('public.email_preferences_id_seq'::regclass);


--
-- Name: email_request_limits id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_request_limits ALTER COLUMN id SET DEFAULT nextval('public.email_request_limits_id_seq'::regclass);


--
-- Name: email_webhook_events id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_webhook_events ALTER COLUMN id SET DEFAULT nextval('public.email_webhook_events_id_seq'::regclass);


--
-- Name: event_agenda_items id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_agenda_items ALTER COLUMN id SET DEFAULT nextval('public.event_agenda_items_id_seq'::regclass);


--
-- Name: event_feedbacks id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_feedbacks ALTER COLUMN id SET DEFAULT nextval('public.event_feedbacks_id_seq'::regclass);


--
-- Name: event_materials id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_materials ALTER COLUMN id SET DEFAULT nextval('public.event_materials_id_seq'::regclass);


--
-- Name: event_registrations id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_registrations ALTER COLUMN id SET DEFAULT nextval('public.event_registrations_id_seq'::regclass);


--
-- Name: event_speakers id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_speakers ALTER COLUMN id SET DEFAULT nextval('public.event_speakers_id_seq'::regclass);


--
-- Name: event_suggestions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_suggestions ALTER COLUMN id SET DEFAULT nextval('public.event_suggestions_id_seq'::regclass);


--
-- Name: events id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events ALTER COLUMN id SET DEFAULT nextval('public.events_id_seq'::regclass);


--
-- Name: goal_attachments id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_attachments ALTER COLUMN id SET DEFAULT nextval('public.goal_attachments_id_seq'::regclass);


--
-- Name: goal_milestones id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_milestones ALTER COLUMN id SET DEFAULT nextval('public.goal_milestones_id_seq'::regclass);


--
-- Name: goal_progress_events id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_progress_events ALTER COLUMN id SET DEFAULT nextval('public.goal_progress_events_id_seq'::regclass);


--
-- Name: goal_updates id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_updates ALTER COLUMN id SET DEFAULT nextval('public.goal_updates_id_seq'::regclass);


--
-- Name: inquiry_entries id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.inquiry_entries ALTER COLUMN id SET DEFAULT nextval('public.inquiry_entries_id_seq'::regclass);


--
-- Name: integration_definitions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.integration_definitions ALTER COLUMN id SET DEFAULT nextval('public.integration_definitions_id_seq'::regclass);


--
-- Name: integration_logs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.integration_logs ALTER COLUMN id SET DEFAULT nextval('public.integration_logs_id_seq'::regclass);


--
-- Name: learning_certificates id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.learning_certificates ALTER COLUMN id SET DEFAULT nextval('public.learning_certificates_id_seq'::regclass);


--
-- Name: learning_enrollments id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.learning_enrollments ALTER COLUMN id SET DEFAULT nextval('public.learning_enrollments_id_seq'::regclass);


--
-- Name: learning_lesson_completions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.learning_lesson_completions ALTER COLUMN id SET DEFAULT nextval('public.learning_lesson_completions_id_seq'::regclass);


--
-- Name: mentee_goals id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentee_goals ALTER COLUMN id SET DEFAULT nextval('public.mentee_goals_id_seq'::regclass);


--
-- Name: mentee_profiles id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentee_profiles ALTER COLUMN id SET DEFAULT nextval('public.mentee_profiles_id_seq'::regclass);


--
-- Name: mentor_applications id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_applications ALTER COLUMN id SET DEFAULT nextval('public.mentor_applications_id_seq'::regclass);


--
-- Name: mentor_bookmarks id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_bookmarks ALTER COLUMN id SET DEFAULT nextval('public.mentor_bookmarks_id_seq'::regclass);


--
-- Name: mentor_goals id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_goals ALTER COLUMN id SET DEFAULT nextval('public.mentor_goals_id_seq'::regclass);


--
-- Name: mentor_profiles id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_profiles ALTER COLUMN id SET DEFAULT nextval('public.mentor_profiles_id_seq'::regclass);


--
-- Name: mentor_skills id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_skills ALTER COLUMN id SET DEFAULT nextval('public.mentor_skills_id_seq'::regclass);


--
-- Name: mentorship_resources id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentorship_resources ALTER COLUMN id SET DEFAULT nextval('public.mentorship_resources_id_seq'::regclass);


--
-- Name: message_broadcasts id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.message_broadcasts ALTER COLUMN id SET DEFAULT nextval('public.message_broadcasts_id_seq'::regclass);


--
-- Name: messaging_blocks id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.messaging_blocks ALTER COLUMN id SET DEFAULT nextval('public.messaging_blocks_id_seq'::regclass);


--
-- Name: messaging_preferences id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.messaging_preferences ALTER COLUMN id SET DEFAULT nextval('public.messaging_preferences_id_seq'::regclass);


--
-- Name: notification_preferences id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_preferences ALTER COLUMN id SET DEFAULT nextval('public.notification_preferences_id_seq'::regclass);


--
-- Name: notifications id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications ALTER COLUMN id SET DEFAULT nextval('public.notifications_id_seq'::regclass);


--
-- Name: platform_integrations id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_integrations ALTER COLUMN id SET DEFAULT nextval('public.platform_integrations_id_seq'::regclass);


--
-- Name: platform_programs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_programs ALTER COLUMN id SET DEFAULT nextval('public.platform_programs_id_seq'::regclass);


--
-- Name: platform_resource_accesses id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_resource_accesses ALTER COLUMN id SET DEFAULT nextval('public.platform_resource_accesses_id_seq'::regclass);


--
-- Name: platform_resources id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_resources ALTER COLUMN id SET DEFAULT nextval('public.platform_resources_id_seq'::regclass);


--
-- Name: profiles id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.profiles ALTER COLUMN id SET DEFAULT nextval('public.profiles_id_seq'::regclass);


--
-- Name: program_goals id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.program_goals ALTER COLUMN id SET DEFAULT nextval('public.program_goals_id_seq'::regclass);


--
-- Name: program_memberships id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.program_memberships ALTER COLUMN id SET DEFAULT nextval('public.program_memberships_id_seq'::regclass);


--
-- Name: program_mentor_assignments id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.program_mentor_assignments ALTER COLUMN id SET DEFAULT nextval('public.program_mentor_assignments_id_seq'::regclass);


--
-- Name: public_inquiries id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.public_inquiries ALTER COLUMN id SET DEFAULT nextval('public.public_inquiries_id_seq'::regclass);


--
-- Name: refresh_tokens id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.refresh_tokens ALTER COLUMN id SET DEFAULT nextval('public.refresh_tokens_id_seq'::regclass);


--
-- Name: report_runs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.report_runs ALTER COLUMN id SET DEFAULT nextval('public.report_runs_id_seq'::regclass);


--
-- Name: report_schedules id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.report_schedules ALTER COLUMN id SET DEFAULT nextval('public.report_schedules_id_seq'::regclass);


--
-- Name: resource_bookmarks id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_bookmarks ALTER COLUMN id SET DEFAULT nextval('public.resource_bookmarks_id_seq'::regclass);


--
-- Name: resource_comments id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_comments ALTER COLUMN id SET DEFAULT nextval('public.resource_comments_id_seq'::regclass);


--
-- Name: resource_contents id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_contents ALTER COLUMN id SET DEFAULT nextval('public.resource_contents_id_seq'::regclass);


--
-- Name: resource_feedbacks id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_feedbacks ALTER COLUMN id SET DEFAULT nextval('public.resource_feedbacks_id_seq'::regclass);


--
-- Name: resource_program_shares id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_program_shares ALTER COLUMN id SET DEFAULT nextval('public.resource_program_shares_id_seq'::regclass);


--
-- Name: resource_progresses id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_progresses ALTER COLUMN id SET DEFAULT nextval('public.resource_progresses_id_seq'::regclass);


--
-- Name: resource_versions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_versions ALTER COLUMN id SET DEFAULT nextval('public.resource_versions_id_seq'::regclass);


--
-- Name: reviews id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews ALTER COLUMN id SET DEFAULT nextval('public.reviews_id_seq'::regclass);


--
-- Name: roles id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.roles ALTER COLUMN id SET DEFAULT nextval('public.roles_id_seq'::regclass);


--
-- Name: saved_reports id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_reports ALTER COLUMN id SET DEFAULT nextval('public.saved_reports_id_seq'::regclass);


--
-- Name: services id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.services ALTER COLUMN id SET DEFAULT nextval('public.services_id_seq'::regclass);


--
-- Name: session_asset_accesses id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_asset_accesses ALTER COLUMN id SET DEFAULT nextval('public.session_asset_accesses_id_seq'::regclass);


--
-- Name: session_assets id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_assets ALTER COLUMN id SET DEFAULT nextval('public.session_assets_id_seq'::regclass);


--
-- Name: session_feedbacks id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_feedbacks ALTER COLUMN id SET DEFAULT nextval('public.session_feedbacks_id_seq'::regclass);


--
-- Name: session_notes id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_notes ALTER COLUMN id SET DEFAULT nextval('public.session_notes_id_seq'::regclass);


--
-- Name: skills id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.skills ALTER COLUMN id SET DEFAULT nextval('public.skills_id_seq'::regclass);


--
-- Name: solid_queue_batch_executions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_batch_executions ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_batch_executions_id_seq'::regclass);


--
-- Name: solid_queue_batches id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_batches ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_batches_id_seq'::regclass);


--
-- Name: solid_queue_blocked_executions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_blocked_executions ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_blocked_executions_id_seq'::regclass);


--
-- Name: solid_queue_claimed_executions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_claimed_executions ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_claimed_executions_id_seq'::regclass);


--
-- Name: solid_queue_failed_executions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_failed_executions ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_failed_executions_id_seq'::regclass);


--
-- Name: solid_queue_jobs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_jobs ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_jobs_id_seq'::regclass);


--
-- Name: solid_queue_pauses id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_pauses ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_pauses_id_seq'::regclass);


--
-- Name: solid_queue_processes id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_processes ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_processes_id_seq'::regclass);


--
-- Name: solid_queue_ready_executions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_ready_executions ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_ready_executions_id_seq'::regclass);


--
-- Name: solid_queue_recurring_executions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_recurring_executions ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_recurring_executions_id_seq'::regclass);


--
-- Name: solid_queue_recurring_tasks id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_recurring_tasks ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_recurring_tasks_id_seq'::regclass);


--
-- Name: solid_queue_scheduled_executions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_scheduled_executions ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_scheduled_executions_id_seq'::regclass);


--
-- Name: solid_queue_semaphores id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_semaphores ALTER COLUMN id SET DEFAULT nextval('public.solid_queue_semaphores_id_seq'::regclass);


--
-- Name: system_setting_audits id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_setting_audits ALTER COLUMN id SET DEFAULT nextval('public.system_setting_audits_id_seq'::regclass);


--
-- Name: system_setting_snapshots id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_setting_snapshots ALTER COLUMN id SET DEFAULT nextval('public.system_setting_snapshots_id_seq'::regclass);


--
-- Name: system_settings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_settings ALTER COLUMN id SET DEFAULT nextval('public.system_settings_id_seq'::regclass);


--
-- Name: user_role_assignments id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_role_assignments ALTER COLUMN id SET DEFAULT nextval('public.user_role_assignments_id_seq'::regclass);


--
-- Name: users id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- Name: account_settings account_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.account_settings
    ADD CONSTRAINT account_settings_pkey PRIMARY KEY (id);


--
-- Name: achievement_awards achievement_awards_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_awards
    ADD CONSTRAINT achievement_awards_pkey PRIMARY KEY (id);


--
-- Name: achievement_criteria achievement_criteria_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_criteria
    ADD CONSTRAINT achievement_criteria_pkey PRIMARY KEY (id);


--
-- Name: achievement_definitions achievement_definitions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_definitions
    ADD CONSTRAINT achievement_definitions_pkey PRIMARY KEY (id);


--
-- Name: achievement_goal_links achievement_goal_links_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_goal_links
    ADD CONSTRAINT achievement_goal_links_pkey PRIMARY KEY (id);


--
-- Name: achievement_notes achievement_notes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_notes
    ADD CONSTRAINT achievement_notes_pkey PRIMARY KEY (id);


--
-- Name: active_storage_attachments active_storage_attachments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_attachments
    ADD CONSTRAINT active_storage_attachments_pkey PRIMARY KEY (id);


--
-- Name: active_storage_blobs active_storage_blobs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_blobs
    ADD CONSTRAINT active_storage_blobs_pkey PRIMARY KEY (id);


--
-- Name: active_storage_variant_records active_storage_variant_records_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_variant_records
    ADD CONSTRAINT active_storage_variant_records_pkey PRIMARY KEY (id);


--
-- Name: administration_audits administration_audits_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.administration_audits
    ADD CONSTRAINT administration_audits_pkey PRIMARY KEY (id);


--
-- Name: ar_internal_metadata ar_internal_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ar_internal_metadata
    ADD CONSTRAINT ar_internal_metadata_pkey PRIMARY KEY (key);


--
-- Name: availability_slots availability_slots_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.availability_slots
    ADD CONSTRAINT availability_slots_pkey PRIMARY KEY (id);


--
-- Name: billing_audit_logs billing_audit_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_audit_logs
    ADD CONSTRAINT billing_audit_logs_pkey PRIMARY KEY (id);


--
-- Name: billing_authorizations billing_authorizations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_authorizations
    ADD CONSTRAINT billing_authorizations_pkey PRIMARY KEY (id);


--
-- Name: billing_commission_rules billing_commission_rules_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_commission_rules
    ADD CONSTRAINT billing_commission_rules_pkey PRIMARY KEY (id);


--
-- Name: billing_documents billing_documents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_documents
    ADD CONSTRAINT billing_documents_pkey PRIMARY KEY (id);


--
-- Name: billing_earnings billing_earnings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_earnings
    ADD CONSTRAINT billing_earnings_pkey PRIMARY KEY (id);


--
-- Name: billing_gateway_events billing_gateway_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_gateway_events
    ADD CONSTRAINT billing_gateway_events_pkey PRIMARY KEY (id);


--
-- Name: billing_ledger_entries billing_ledger_entries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_ledger_entries
    ADD CONSTRAINT billing_ledger_entries_pkey PRIMARY KEY (id);


--
-- Name: billing_ledger_transactions billing_ledger_transactions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_ledger_transactions
    ADD CONSTRAINT billing_ledger_transactions_pkey PRIMARY KEY (id);


--
-- Name: billing_offerings billing_offerings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_offerings
    ADD CONSTRAINT billing_offerings_pkey PRIMARY KEY (id);


--
-- Name: billing_orders billing_orders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_orders
    ADD CONSTRAINT billing_orders_pkey PRIMARY KEY (id);


--
-- Name: billing_payment_attempts billing_payment_attempts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_payment_attempts
    ADD CONSTRAINT billing_payment_attempts_pkey PRIMARY KEY (id);


--
-- Name: billing_payout_methods billing_payout_methods_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_payout_methods
    ADD CONSTRAINT billing_payout_methods_pkey PRIMARY KEY (id);


--
-- Name: billing_plans billing_plans_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_plans
    ADD CONSTRAINT billing_plans_pkey PRIMARY KEY (id);


--
-- Name: billing_prices billing_prices_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_prices
    ADD CONSTRAINT billing_prices_pkey PRIMARY KEY (id);


--
-- Name: billing_requests billing_requests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_requests
    ADD CONSTRAINT billing_requests_pkey PRIMARY KEY (id);


--
-- Name: billing_subscriptions billing_subscriptions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_subscriptions
    ADD CONSTRAINT billing_subscriptions_pkey PRIMARY KEY (id);


--
-- Name: booking_participants booking_participants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_participants
    ADD CONSTRAINT booking_participants_pkey PRIMARY KEY (id);


--
-- Name: bookings bookings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT bookings_pkey PRIMARY KEY (id);


--
-- Name: categories categories_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_pkey PRIMARY KEY (id);


--
-- Name: chat_messages chat_messages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.chat_messages
    ADD CONSTRAINT chat_messages_pkey PRIMARY KEY (id);


--
-- Name: conversation_memberships conversation_memberships_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.conversation_memberships
    ADD CONSTRAINT conversation_memberships_pkey PRIMARY KEY (id);


--
-- Name: conversations conversations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.conversations
    ADD CONSTRAINT conversations_pkey PRIMARY KEY (id);


--
-- Name: email_deliveries email_deliveries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_deliveries
    ADD CONSTRAINT email_deliveries_pkey PRIMARY KEY (id);


--
-- Name: email_preferences email_preferences_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_preferences
    ADD CONSTRAINT email_preferences_pkey PRIMARY KEY (id);


--
-- Name: email_request_limits email_request_limits_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_request_limits
    ADD CONSTRAINT email_request_limits_pkey PRIMARY KEY (id);


--
-- Name: email_webhook_events email_webhook_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_webhook_events
    ADD CONSTRAINT email_webhook_events_pkey PRIMARY KEY (id);


--
-- Name: event_agenda_items event_agenda_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_agenda_items
    ADD CONSTRAINT event_agenda_items_pkey PRIMARY KEY (id);


--
-- Name: event_feedbacks event_feedbacks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_feedbacks
    ADD CONSTRAINT event_feedbacks_pkey PRIMARY KEY (id);


--
-- Name: event_materials event_materials_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_materials
    ADD CONSTRAINT event_materials_pkey PRIMARY KEY (id);


--
-- Name: event_registrations event_registrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_registrations
    ADD CONSTRAINT event_registrations_pkey PRIMARY KEY (id);


--
-- Name: event_speakers event_speakers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_speakers
    ADD CONSTRAINT event_speakers_pkey PRIMARY KEY (id);


--
-- Name: event_suggestions event_suggestions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_suggestions
    ADD CONSTRAINT event_suggestions_pkey PRIMARY KEY (id);


--
-- Name: events events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT events_pkey PRIMARY KEY (id);


--
-- Name: goal_attachments goal_attachments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_attachments
    ADD CONSTRAINT goal_attachments_pkey PRIMARY KEY (id);


--
-- Name: goal_milestones goal_milestones_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_milestones
    ADD CONSTRAINT goal_milestones_pkey PRIMARY KEY (id);


--
-- Name: goal_progress_events goal_progress_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_progress_events
    ADD CONSTRAINT goal_progress_events_pkey PRIMARY KEY (id);


--
-- Name: goal_updates goal_updates_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_updates
    ADD CONSTRAINT goal_updates_pkey PRIMARY KEY (id);


--
-- Name: inquiry_entries inquiry_entries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.inquiry_entries
    ADD CONSTRAINT inquiry_entries_pkey PRIMARY KEY (id);


--
-- Name: integration_definitions integration_definitions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.integration_definitions
    ADD CONSTRAINT integration_definitions_pkey PRIMARY KEY (id);


--
-- Name: integration_logs integration_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.integration_logs
    ADD CONSTRAINT integration_logs_pkey PRIMARY KEY (id);


--
-- Name: learning_certificates learning_certificates_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.learning_certificates
    ADD CONSTRAINT learning_certificates_pkey PRIMARY KEY (id);


--
-- Name: learning_enrollments learning_enrollments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.learning_enrollments
    ADD CONSTRAINT learning_enrollments_pkey PRIMARY KEY (id);


--
-- Name: learning_lesson_completions learning_lesson_completions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.learning_lesson_completions
    ADD CONSTRAINT learning_lesson_completions_pkey PRIMARY KEY (id);


--
-- Name: mentee_goals mentee_goals_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentee_goals
    ADD CONSTRAINT mentee_goals_pkey PRIMARY KEY (id);


--
-- Name: mentee_profiles mentee_profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentee_profiles
    ADD CONSTRAINT mentee_profiles_pkey PRIMARY KEY (id);


--
-- Name: mentor_applications mentor_applications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_applications
    ADD CONSTRAINT mentor_applications_pkey PRIMARY KEY (id);


--
-- Name: mentor_bookmarks mentor_bookmarks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_bookmarks
    ADD CONSTRAINT mentor_bookmarks_pkey PRIMARY KEY (id);


--
-- Name: mentor_goals mentor_goals_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_goals
    ADD CONSTRAINT mentor_goals_pkey PRIMARY KEY (id);


--
-- Name: mentor_profiles mentor_profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_profiles
    ADD CONSTRAINT mentor_profiles_pkey PRIMARY KEY (id);


--
-- Name: mentor_skills mentor_skills_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_skills
    ADD CONSTRAINT mentor_skills_pkey PRIMARY KEY (id);


--
-- Name: mentorship_resources mentorship_resources_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentorship_resources
    ADD CONSTRAINT mentorship_resources_pkey PRIMARY KEY (id);


--
-- Name: message_broadcasts message_broadcasts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.message_broadcasts
    ADD CONSTRAINT message_broadcasts_pkey PRIMARY KEY (id);


--
-- Name: messaging_blocks messaging_blocks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.messaging_blocks
    ADD CONSTRAINT messaging_blocks_pkey PRIMARY KEY (id);


--
-- Name: messaging_preferences messaging_preferences_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.messaging_preferences
    ADD CONSTRAINT messaging_preferences_pkey PRIMARY KEY (id);


--
-- Name: notification_preferences notification_preferences_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_preferences
    ADD CONSTRAINT notification_preferences_pkey PRIMARY KEY (id);


--
-- Name: notifications notifications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);


--
-- Name: platform_integrations platform_integrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_integrations
    ADD CONSTRAINT platform_integrations_pkey PRIMARY KEY (id);


--
-- Name: platform_programs platform_programs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_programs
    ADD CONSTRAINT platform_programs_pkey PRIMARY KEY (id);


--
-- Name: platform_resource_accesses platform_resource_accesses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_resource_accesses
    ADD CONSTRAINT platform_resource_accesses_pkey PRIMARY KEY (id);


--
-- Name: platform_resources platform_resources_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_resources
    ADD CONSTRAINT platform_resources_pkey PRIMARY KEY (id);


--
-- Name: profiles profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_pkey PRIMARY KEY (id);


--
-- Name: program_goals program_goals_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.program_goals
    ADD CONSTRAINT program_goals_pkey PRIMARY KEY (id);


--
-- Name: program_memberships program_memberships_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.program_memberships
    ADD CONSTRAINT program_memberships_pkey PRIMARY KEY (id);


--
-- Name: program_mentor_assignments program_mentor_assignments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.program_mentor_assignments
    ADD CONSTRAINT program_mentor_assignments_pkey PRIMARY KEY (id);


--
-- Name: public_inquiries public_inquiries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.public_inquiries
    ADD CONSTRAINT public_inquiries_pkey PRIMARY KEY (id);


--
-- Name: refresh_tokens refresh_tokens_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.refresh_tokens
    ADD CONSTRAINT refresh_tokens_pkey PRIMARY KEY (id);


--
-- Name: report_runs report_runs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.report_runs
    ADD CONSTRAINT report_runs_pkey PRIMARY KEY (id);


--
-- Name: report_schedules report_schedules_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.report_schedules
    ADD CONSTRAINT report_schedules_pkey PRIMARY KEY (id);


--
-- Name: resource_bookmarks resource_bookmarks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_bookmarks
    ADD CONSTRAINT resource_bookmarks_pkey PRIMARY KEY (id);


--
-- Name: resource_comments resource_comments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_comments
    ADD CONSTRAINT resource_comments_pkey PRIMARY KEY (id);


--
-- Name: resource_contents resource_contents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_contents
    ADD CONSTRAINT resource_contents_pkey PRIMARY KEY (id);


--
-- Name: resource_feedbacks resource_feedbacks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_feedbacks
    ADD CONSTRAINT resource_feedbacks_pkey PRIMARY KEY (id);


--
-- Name: resource_program_shares resource_program_shares_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_program_shares
    ADD CONSTRAINT resource_program_shares_pkey PRIMARY KEY (id);


--
-- Name: resource_progresses resource_progresses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_progresses
    ADD CONSTRAINT resource_progresses_pkey PRIMARY KEY (id);


--
-- Name: resource_versions resource_versions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_versions
    ADD CONSTRAINT resource_versions_pkey PRIMARY KEY (id);


--
-- Name: reviews reviews_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_pkey PRIMARY KEY (id);


--
-- Name: roles roles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.roles
    ADD CONSTRAINT roles_pkey PRIMARY KEY (id);


--
-- Name: saved_reports saved_reports_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_reports
    ADD CONSTRAINT saved_reports_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: services services_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.services
    ADD CONSTRAINT services_pkey PRIMARY KEY (id);


--
-- Name: session_asset_accesses session_asset_accesses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_asset_accesses
    ADD CONSTRAINT session_asset_accesses_pkey PRIMARY KEY (id);


--
-- Name: session_assets session_assets_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_assets
    ADD CONSTRAINT session_assets_pkey PRIMARY KEY (id);


--
-- Name: session_feedbacks session_feedbacks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_feedbacks
    ADD CONSTRAINT session_feedbacks_pkey PRIMARY KEY (id);


--
-- Name: session_notes session_notes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_notes
    ADD CONSTRAINT session_notes_pkey PRIMARY KEY (id);


--
-- Name: skills skills_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.skills
    ADD CONSTRAINT skills_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_batch_executions solid_queue_batch_executions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_batch_executions
    ADD CONSTRAINT solid_queue_batch_executions_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_batches solid_queue_batches_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_batches
    ADD CONSTRAINT solid_queue_batches_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_blocked_executions solid_queue_blocked_executions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_blocked_executions
    ADD CONSTRAINT solid_queue_blocked_executions_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_claimed_executions solid_queue_claimed_executions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_claimed_executions
    ADD CONSTRAINT solid_queue_claimed_executions_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_failed_executions solid_queue_failed_executions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_failed_executions
    ADD CONSTRAINT solid_queue_failed_executions_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_jobs solid_queue_jobs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_jobs
    ADD CONSTRAINT solid_queue_jobs_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_pauses solid_queue_pauses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_pauses
    ADD CONSTRAINT solid_queue_pauses_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_processes solid_queue_processes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_processes
    ADD CONSTRAINT solid_queue_processes_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_ready_executions solid_queue_ready_executions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_ready_executions
    ADD CONSTRAINT solid_queue_ready_executions_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_recurring_executions solid_queue_recurring_executions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_recurring_executions
    ADD CONSTRAINT solid_queue_recurring_executions_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_recurring_tasks solid_queue_recurring_tasks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_recurring_tasks
    ADD CONSTRAINT solid_queue_recurring_tasks_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_scheduled_executions solid_queue_scheduled_executions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_scheduled_executions
    ADD CONSTRAINT solid_queue_scheduled_executions_pkey PRIMARY KEY (id);


--
-- Name: solid_queue_semaphores solid_queue_semaphores_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_semaphores
    ADD CONSTRAINT solid_queue_semaphores_pkey PRIMARY KEY (id);


--
-- Name: system_setting_audits system_setting_audits_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_setting_audits
    ADD CONSTRAINT system_setting_audits_pkey PRIMARY KEY (id);


--
-- Name: system_setting_snapshots system_setting_snapshots_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_setting_snapshots
    ADD CONSTRAINT system_setting_snapshots_pkey PRIMARY KEY (id);


--
-- Name: system_settings system_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_settings
    ADD CONSTRAINT system_settings_pkey PRIMARY KEY (id);


--
-- Name: user_role_assignments user_role_assignments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_role_assignments
    ADD CONSTRAINT user_role_assignments_pkey PRIMARY KEY (id);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: billing_earning_order_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX billing_earning_order_unique ON public.billing_earnings USING btree (order_id);


--
-- Name: billing_one_active_attempt; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX billing_one_active_attempt ON public.billing_payment_attempts USING btree (order_id) WHERE ((status)::text = ANY (ARRAY[('created'::character varying)::text, ('submitting'::character varying)::text, ('pending'::character varying)::text, ('uncertain'::character varying)::text]));


--
-- Name: billing_subscription_order_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX billing_subscription_order_unique ON public.billing_subscriptions USING btree (order_id);


--
-- Name: idx_on_resource_type_published_archived_a37713bc0b; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_on_resource_type_published_archived_a37713bc0b ON public.platform_resources USING btree (resource_type, published, archived);


--
-- Name: index_account_settings_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_account_settings_on_user_id ON public.account_settings USING btree (user_id);


--
-- Name: index_achievement_awards_on_achievement_definition_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_achievement_awards_on_achievement_definition_id ON public.achievement_awards USING btree (achievement_definition_id);


--
-- Name: index_achievement_awards_on_awarded_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_achievement_awards_on_awarded_at ON public.achievement_awards USING btree (awarded_at);


--
-- Name: index_achievement_awards_on_identifier; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_achievement_awards_on_identifier ON public.achievement_awards USING btree (identifier);


--
-- Name: index_achievement_awards_on_issuer_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_achievement_awards_on_issuer_id ON public.achievement_awards USING btree (issuer_id);


--
-- Name: index_achievement_awards_on_platform_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_achievement_awards_on_platform_program_id ON public.achievement_awards USING btree (platform_program_id);


--
-- Name: index_achievement_awards_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_achievement_awards_on_user_id ON public.achievement_awards USING btree (user_id);


--
-- Name: index_achievement_criteria_on_achievement_award_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_achievement_criteria_on_achievement_award_id ON public.achievement_criteria USING btree (achievement_award_id);


--
-- Name: index_achievement_goal_links_on_mentee_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_achievement_goal_links_on_mentee_goal_id ON public.achievement_goal_links USING btree (mentee_goal_id);


--
-- Name: index_achievement_notes_on_achievement_key_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_achievement_notes_on_achievement_key_and_created_at ON public.achievement_notes USING btree (achievement_key, created_at);


--
-- Name: index_achievement_notes_on_author_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_achievement_notes_on_author_id ON public.achievement_notes USING btree (author_id);


--
-- Name: index_active_storage_attachments_on_blob_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_active_storage_attachments_on_blob_id ON public.active_storage_attachments USING btree (blob_id);


--
-- Name: index_active_storage_attachments_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_attachments_uniqueness ON public.active_storage_attachments USING btree (record_type, record_id, name, blob_id);


--
-- Name: index_active_storage_blobs_on_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_blobs_on_key ON public.active_storage_blobs USING btree (key);


--
-- Name: index_active_storage_variant_records_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_variant_records_uniqueness ON public.active_storage_variant_records USING btree (blob_id, variation_digest);


--
-- Name: index_administration_audits_on_actor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_administration_audits_on_actor_id ON public.administration_audits USING btree (actor_id);


--
-- Name: index_availability_slots_on_mentor_id_and_starts_at; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_availability_slots_on_mentor_id_and_starts_at ON public.availability_slots USING btree (mentor_id, starts_at);


--
-- Name: index_billing_audit_logs_on_actor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_audit_logs_on_actor_id ON public.billing_audit_logs USING btree (actor_id);


--
-- Name: index_billing_audit_logs_on_target; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_audit_logs_on_target ON public.billing_audit_logs USING btree (target_type, target_id);


--
-- Name: index_billing_authorizations_on_beneficiary_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_authorizations_on_beneficiary_id ON public.billing_authorizations USING btree (beneficiary_id);


--
-- Name: index_billing_authorizations_on_payer_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_authorizations_on_payer_id ON public.billing_authorizations USING btree (payer_id);


--
-- Name: index_billing_authorizations_on_verified_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_authorizations_on_verified_by_id ON public.billing_authorizations USING btree (verified_by_id);


--
-- Name: index_billing_commission_rules_on_created_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_commission_rules_on_created_by_id ON public.billing_commission_rules USING btree (created_by_id);


--
-- Name: index_billing_documents_on_order_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_documents_on_order_id ON public.billing_documents USING btree (order_id);


--
-- Name: index_billing_documents_on_order_id_and_kind; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_billing_documents_on_order_id_and_kind ON public.billing_documents USING btree (order_id, kind);


--
-- Name: index_billing_documents_on_reference; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_billing_documents_on_reference ON public.billing_documents USING btree (reference);


--
-- Name: index_billing_earnings_on_mentor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_earnings_on_mentor_id ON public.billing_earnings USING btree (mentor_id);


--
-- Name: index_billing_earnings_on_order_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_earnings_on_order_id ON public.billing_earnings USING btree (order_id);


--
-- Name: index_billing_gateway_events_on_fingerprint; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_billing_gateway_events_on_fingerprint ON public.billing_gateway_events USING btree (fingerprint);


--
-- Name: index_billing_gateway_events_on_payment_attempt_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_gateway_events_on_payment_attempt_id ON public.billing_gateway_events USING btree (payment_attempt_id);


--
-- Name: index_billing_ledger_entries_on_ledger_transaction_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_ledger_entries_on_ledger_transaction_id ON public.billing_ledger_entries USING btree (ledger_transaction_id);


--
-- Name: index_billing_ledger_entries_on_owner_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_ledger_entries_on_owner_id ON public.billing_ledger_entries USING btree (owner_id);


--
-- Name: index_billing_ledger_transactions_on_order_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_ledger_transactions_on_order_id ON public.billing_ledger_transactions USING btree (order_id);


--
-- Name: index_billing_ledger_transactions_on_reference; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_billing_ledger_transactions_on_reference ON public.billing_ledger_transactions USING btree (reference);


--
-- Name: index_billing_offerings_on_source; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_offerings_on_source ON public.billing_offerings USING btree (source_type, source_id);


--
-- Name: index_billing_offerings_on_source_type_and_source_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_billing_offerings_on_source_type_and_source_id ON public.billing_offerings USING btree (source_type, source_id);


--
-- Name: index_billing_orders_on_beneficiary_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_orders_on_beneficiary_id ON public.billing_orders USING btree (beneficiary_id);


--
-- Name: index_billing_orders_on_payer_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_orders_on_payer_id ON public.billing_orders USING btree (payer_id);


--
-- Name: index_billing_orders_on_payer_id_and_idempotency_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_billing_orders_on_payer_id_and_idempotency_key ON public.billing_orders USING btree (payer_id, idempotency_key);


--
-- Name: index_billing_orders_on_provider_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_orders_on_provider_id ON public.billing_orders USING btree (provider_id);


--
-- Name: index_billing_orders_on_reference; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_billing_orders_on_reference ON public.billing_orders USING btree (reference);


--
-- Name: index_billing_orders_on_source; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_orders_on_source ON public.billing_orders USING btree (source_type, source_id);


--
-- Name: index_billing_payment_attempts_on_mode_and_tracking_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_billing_payment_attempts_on_mode_and_tracking_id ON public.billing_payment_attempts USING btree (mode, tracking_id) WHERE (tracking_id IS NOT NULL);


--
-- Name: index_billing_payment_attempts_on_order_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_payment_attempts_on_order_id ON public.billing_payment_attempts USING btree (order_id);


--
-- Name: index_billing_payment_attempts_on_reference; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_billing_payment_attempts_on_reference ON public.billing_payment_attempts USING btree (reference);


--
-- Name: index_billing_payout_methods_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_payout_methods_on_user_id ON public.billing_payout_methods USING btree (user_id);


--
-- Name: index_billing_payout_methods_on_verified_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_payout_methods_on_verified_by_id ON public.billing_payout_methods USING btree (verified_by_id);


--
-- Name: index_billing_prices_on_plan_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_prices_on_plan_id ON public.billing_prices USING btree (plan_id);


--
-- Name: index_billing_requests_on_approver_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_requests_on_approver_id ON public.billing_requests USING btree (approver_id);


--
-- Name: index_billing_requests_on_order_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_requests_on_order_id ON public.billing_requests USING btree (order_id);


--
-- Name: index_billing_requests_on_requester_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_requests_on_requester_id ON public.billing_requests USING btree (requester_id);


--
-- Name: index_billing_subscriptions_on_beneficiary_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_subscriptions_on_beneficiary_id ON public.billing_subscriptions USING btree (beneficiary_id);


--
-- Name: index_billing_subscriptions_on_order_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_subscriptions_on_order_id ON public.billing_subscriptions USING btree (order_id);


--
-- Name: index_billing_subscriptions_on_payer_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_subscriptions_on_payer_id ON public.billing_subscriptions USING btree (payer_id);


--
-- Name: index_billing_subscriptions_on_plan_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_subscriptions_on_plan_id ON public.billing_subscriptions USING btree (plan_id);


--
-- Name: index_billing_subscriptions_on_price_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_billing_subscriptions_on_price_id ON public.billing_subscriptions USING btree (price_id);


--
-- Name: index_booking_participants_on_booking_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_booking_participants_on_booking_id ON public.booking_participants USING btree (booking_id);


--
-- Name: index_booking_participants_on_booking_id_and_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_booking_participants_on_booking_id_and_user_id ON public.booking_participants USING btree (booking_id, user_id);


--
-- Name: index_booking_participants_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_booking_participants_on_user_id ON public.booking_participants USING btree (user_id);


--
-- Name: index_bookings_on_mentee_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_bookings_on_mentee_id ON public.bookings USING btree (mentee_id);


--
-- Name: index_bookings_on_mentor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_bookings_on_mentor_id ON public.bookings USING btree (mentor_id);


--
-- Name: index_bookings_on_platform_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_bookings_on_platform_program_id ON public.bookings USING btree (platform_program_id);


--
-- Name: index_bookings_on_scheduled_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_bookings_on_scheduled_at ON public.bookings USING btree (scheduled_at);


--
-- Name: index_bookings_on_service_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_bookings_on_service_id ON public.bookings USING btree (service_id);


--
-- Name: index_bookings_on_session_category_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_bookings_on_session_category_id ON public.bookings USING btree (session_category_id);


--
-- Name: index_bookings_on_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_bookings_on_status ON public.bookings USING btree (status);


--
-- Name: index_categories_on_is_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_categories_on_is_active ON public.categories USING btree (is_active);


--
-- Name: index_categories_on_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_categories_on_name ON public.categories USING btree (name);


--
-- Name: index_categories_on_parent_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_categories_on_parent_id ON public.categories USING btree (parent_id);


--
-- Name: index_categories_on_position; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_categories_on_position ON public.categories USING btree ("position");


--
-- Name: index_categories_on_slug; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_categories_on_slug ON public.categories USING btree (slug);


--
-- Name: index_chat_messages_on_client_nonce; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_chat_messages_on_client_nonce ON public.chat_messages USING btree (conversation_id, sender_id, client_nonce);


--
-- Name: index_chat_messages_on_conversation_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_chat_messages_on_conversation_id ON public.chat_messages USING btree (conversation_id);


--
-- Name: index_chat_messages_on_sender_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_chat_messages_on_sender_id ON public.chat_messages USING btree (sender_id);


--
-- Name: index_conversation_memberships_on_conversation_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_conversation_memberships_on_conversation_id ON public.conversation_memberships USING btree (conversation_id);


--
-- Name: index_conversation_memberships_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_conversation_memberships_on_user_id ON public.conversation_memberships USING btree (user_id);


--
-- Name: index_conversations_on_creator_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_conversations_on_creator_id ON public.conversations USING btree (creator_id);


--
-- Name: index_conversations_on_direct_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_conversations_on_direct_key ON public.conversations USING btree (direct_key);


--
-- Name: index_conversations_on_platform_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_conversations_on_platform_program_id ON public.conversations USING btree (platform_program_id);


--
-- Name: index_email_deliveries_on_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_email_deliveries_on_created_at ON public.email_deliveries USING btree (created_at);


--
-- Name: index_email_deliveries_on_idempotency_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_email_deliveries_on_idempotency_key ON public.email_deliveries USING btree (idempotency_key);


--
-- Name: index_email_deliveries_on_provider_message_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_email_deliveries_on_provider_message_id ON public.email_deliveries USING btree (provider_message_id);


--
-- Name: index_email_deliveries_on_recipient_email_and_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_email_deliveries_on_recipient_email_and_status ON public.email_deliveries USING btree (recipient_email, status);


--
-- Name: index_email_deliveries_on_status_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_email_deliveries_on_status_and_created_at ON public.email_deliveries USING btree (status, created_at);


--
-- Name: index_email_deliveries_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_email_deliveries_on_user_id ON public.email_deliveries USING btree (user_id);


--
-- Name: index_email_preferences_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_email_preferences_on_user_id ON public.email_preferences USING btree (user_id);


--
-- Name: index_email_request_limits_on_digest_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_email_request_limits_on_digest_and_created_at ON public.email_request_limits USING btree (digest, created_at);


--
-- Name: index_email_webhook_events_on_email_delivery_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_email_webhook_events_on_email_delivery_id ON public.email_webhook_events USING btree (email_delivery_id);


--
-- Name: index_email_webhook_events_on_event_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_email_webhook_events_on_event_id ON public.email_webhook_events USING btree (event_id);


--
-- Name: index_email_webhook_events_on_processed_at_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_email_webhook_events_on_processed_at_and_created_at ON public.email_webhook_events USING btree (processed_at, created_at);


--
-- Name: index_event_agenda_items_on_event_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_event_agenda_items_on_event_id ON public.event_agenda_items USING btree (event_id);


--
-- Name: index_event_feedbacks_on_event_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_event_feedbacks_on_event_id ON public.event_feedbacks USING btree (event_id);


--
-- Name: index_event_feedbacks_on_event_id_and_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_event_feedbacks_on_event_id_and_user_id ON public.event_feedbacks USING btree (event_id, user_id);


--
-- Name: index_event_feedbacks_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_event_feedbacks_on_user_id ON public.event_feedbacks USING btree (user_id);


--
-- Name: index_event_materials_on_event_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_event_materials_on_event_id ON public.event_materials USING btree (event_id);


--
-- Name: index_event_registrations_on_event_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_event_registrations_on_event_id ON public.event_registrations USING btree (event_id);


--
-- Name: index_event_registrations_on_event_id_and_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_event_registrations_on_event_id_and_user_id ON public.event_registrations USING btree (event_id, user_id);


--
-- Name: index_event_registrations_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_event_registrations_on_user_id ON public.event_registrations USING btree (user_id);


--
-- Name: index_event_speakers_on_event_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_event_speakers_on_event_id ON public.event_speakers USING btree (event_id);


--
-- Name: index_event_suggestions_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_event_suggestions_on_user_id ON public.event_suggestions USING btree (user_id);


--
-- Name: index_events_on_deleted_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_events_on_deleted_at ON public.events USING btree (deleted_at);


--
-- Name: index_events_on_organizer_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_events_on_organizer_id ON public.events USING btree (organizer_id);


--
-- Name: index_events_on_platform_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_events_on_platform_program_id ON public.events USING btree (platform_program_id);


--
-- Name: index_events_on_starts_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_events_on_starts_at ON public.events USING btree (starts_at);


--
-- Name: index_events_on_status_and_starts_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_events_on_status_and_starts_at ON public.events USING btree (status, starts_at);


--
-- Name: index_goal_attachments_on_author_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_attachments_on_author_id ON public.goal_attachments USING btree (author_id);


--
-- Name: index_goal_attachments_on_mentee_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_attachments_on_mentee_goal_id ON public.goal_attachments USING btree (mentee_goal_id);


--
-- Name: index_goal_attachments_on_mentor_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_attachments_on_mentor_goal_id ON public.goal_attachments USING btree (mentor_goal_id);


--
-- Name: index_goal_attachments_on_program_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_attachments_on_program_goal_id ON public.goal_attachments USING btree (program_goal_id);


--
-- Name: index_goal_milestones_on_mentee_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_milestones_on_mentee_goal_id ON public.goal_milestones USING btree (mentee_goal_id);


--
-- Name: index_goal_milestones_on_mentor_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_milestones_on_mentor_goal_id ON public.goal_milestones USING btree (mentor_goal_id);


--
-- Name: index_goal_milestones_on_program_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_milestones_on_program_goal_id ON public.goal_milestones USING btree (program_goal_id);


--
-- Name: index_goal_progress_events_on_mentee_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_progress_events_on_mentee_goal_id ON public.goal_progress_events USING btree (mentee_goal_id);


--
-- Name: index_goal_progress_events_on_mentee_goal_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_progress_events_on_mentee_goal_id_and_created_at ON public.goal_progress_events USING btree (mentee_goal_id, created_at);


--
-- Name: index_goal_progress_events_on_mentor_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_progress_events_on_mentor_goal_id ON public.goal_progress_events USING btree (mentor_goal_id);


--
-- Name: index_goal_progress_events_on_mentor_goal_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_progress_events_on_mentor_goal_id_and_created_at ON public.goal_progress_events USING btree (mentor_goal_id, created_at);


--
-- Name: index_goal_progress_events_on_program_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_progress_events_on_program_goal_id ON public.goal_progress_events USING btree (program_goal_id);


--
-- Name: index_goal_progress_events_on_program_goal_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_progress_events_on_program_goal_id_and_created_at ON public.goal_progress_events USING btree (program_goal_id, created_at);


--
-- Name: index_goal_updates_on_author_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_updates_on_author_id ON public.goal_updates USING btree (author_id);


--
-- Name: index_goal_updates_on_mentee_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_updates_on_mentee_goal_id ON public.goal_updates USING btree (mentee_goal_id);


--
-- Name: index_goal_updates_on_mentor_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_updates_on_mentor_goal_id ON public.goal_updates USING btree (mentor_goal_id);


--
-- Name: index_goal_updates_on_program_goal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_goal_updates_on_program_goal_id ON public.goal_updates USING btree (program_goal_id);


--
-- Name: index_inquiries_contact_workflow; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_inquiries_contact_workflow ON public.public_inquiries USING btree (workflow_status, priority, created_at);


--
-- Name: index_inquiry_entries_on_author_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_inquiry_entries_on_author_id ON public.inquiry_entries USING btree (author_id);


--
-- Name: index_inquiry_entries_on_public_inquiry_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_inquiry_entries_on_public_inquiry_id ON public.inquiry_entries USING btree (public_inquiry_id);


--
-- Name: index_inquiry_entries_on_public_inquiry_id_and_client_nonce; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_inquiry_entries_on_public_inquiry_id_and_client_nonce ON public.inquiry_entries USING btree (public_inquiry_id, client_nonce);


--
-- Name: index_integration_definitions_on_provider_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_integration_definitions_on_provider_key ON public.integration_definitions USING btree (provider_key);


--
-- Name: index_integration_definitions_on_updated_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_integration_definitions_on_updated_by_id ON public.integration_definitions USING btree (updated_by_id);


--
-- Name: index_integration_logs_on_actor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_integration_logs_on_actor_id ON public.integration_logs USING btree (actor_id);


--
-- Name: index_integration_logs_on_provider_key_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_integration_logs_on_provider_key_and_created_at ON public.integration_logs USING btree (provider_key, created_at);


--
-- Name: index_learning_certificates_on_identifier; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_learning_certificates_on_identifier ON public.learning_certificates USING btree (identifier);


--
-- Name: index_learning_certificates_on_learning_enrollment_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_learning_certificates_on_learning_enrollment_id ON public.learning_certificates USING btree (learning_enrollment_id);


--
-- Name: index_learning_enrollments_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_learning_enrollments_on_user_id ON public.learning_enrollments USING btree (user_id);


--
-- Name: index_learning_enrollments_on_user_id_and_course_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_learning_enrollments_on_user_id_and_course_key ON public.learning_enrollments USING btree (user_id, course_key);


--
-- Name: index_learning_lesson_completions_on_learning_enrollment_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_learning_lesson_completions_on_learning_enrollment_id ON public.learning_lesson_completions USING btree (learning_enrollment_id);


--
-- Name: index_lesson_completions_on_enrollment_and_lesson; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_lesson_completions_on_enrollment_and_lesson ON public.learning_lesson_completions USING btree (learning_enrollment_id, lesson_key);


--
-- Name: index_memberships_on_conversation_and_user; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_memberships_on_conversation_and_user ON public.conversation_memberships USING btree (conversation_id, user_id);


--
-- Name: index_mentee_goals_on_platform_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentee_goals_on_platform_program_id ON public.mentee_goals USING btree (platform_program_id);


--
-- Name: index_mentee_goals_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentee_goals_on_user_id ON public.mentee_goals USING btree (user_id);


--
-- Name: index_mentee_profiles_on_assigned_mentor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentee_profiles_on_assigned_mentor_id ON public.mentee_profiles USING btree (assigned_mentor_id);


--
-- Name: index_mentee_profiles_on_primary_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentee_profiles_on_primary_program_id ON public.mentee_profiles USING btree (primary_program_id);


--
-- Name: index_mentee_profiles_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_mentee_profiles_on_user_id ON public.mentee_profiles USING btree (user_id);


--
-- Name: index_mentor_applications_on_reviewed_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentor_applications_on_reviewed_by_id ON public.mentor_applications USING btree (reviewed_by_id);


--
-- Name: index_mentor_applications_on_status_and_submitted_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentor_applications_on_status_and_submitted_at ON public.mentor_applications USING btree (status, submitted_at);


--
-- Name: index_mentor_applications_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_mentor_applications_on_user_id ON public.mentor_applications USING btree (user_id);


--
-- Name: index_mentor_bookmarks_on_mentor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentor_bookmarks_on_mentor_id ON public.mentor_bookmarks USING btree (mentor_id);


--
-- Name: index_mentor_bookmarks_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentor_bookmarks_on_user_id ON public.mentor_bookmarks USING btree (user_id);


--
-- Name: index_mentor_bookmarks_on_user_id_and_mentor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_mentor_bookmarks_on_user_id_and_mentor_id ON public.mentor_bookmarks USING btree (user_id, mentor_id);


--
-- Name: index_mentor_goals_on_platform_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentor_goals_on_platform_program_id ON public.mentor_goals USING btree (platform_program_id);


--
-- Name: index_mentor_goals_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentor_goals_on_user_id ON public.mentor_goals USING btree (user_id);


--
-- Name: index_mentor_profiles_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_mentor_profiles_on_user_id ON public.mentor_profiles USING btree (user_id);


--
-- Name: index_mentor_skills_on_mentor_profile_id_and_skill_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_mentor_skills_on_mentor_profile_id_and_skill_id ON public.mentor_skills USING btree (mentor_profile_id, skill_id);


--
-- Name: index_mentor_skills_on_skill_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentor_skills_on_skill_id ON public.mentor_skills USING btree (skill_id);


--
-- Name: index_mentorship_resources_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_mentorship_resources_on_user_id ON public.mentorship_resources USING btree (user_id);


--
-- Name: index_message_broadcasts_on_sender_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_message_broadcasts_on_sender_id ON public.message_broadcasts USING btree (sender_id);


--
-- Name: index_message_broadcasts_on_sender_id_and_client_nonce; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_message_broadcasts_on_sender_id_and_client_nonce ON public.message_broadcasts USING btree (sender_id, client_nonce);


--
-- Name: index_messaging_blocks_on_blocked_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_messaging_blocks_on_blocked_id ON public.messaging_blocks USING btree (blocked_id);


--
-- Name: index_messaging_blocks_on_blocker_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_messaging_blocks_on_blocker_id ON public.messaging_blocks USING btree (blocker_id);


--
-- Name: index_messaging_blocks_on_blocker_id_and_blocked_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_messaging_blocks_on_blocker_id_and_blocked_id ON public.messaging_blocks USING btree (blocker_id, blocked_id);


--
-- Name: index_messaging_preferences_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_messaging_preferences_on_user_id ON public.messaging_preferences USING btree (user_id);


--
-- Name: index_notification_preferences_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_notification_preferences_on_user_id ON public.notification_preferences USING btree (user_id);


--
-- Name: index_notifications_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_notifications_on_user_id ON public.notifications USING btree (user_id);


--
-- Name: index_notifications_on_user_id_and_read_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_notifications_on_user_id_and_read_and_created_at ON public.notifications USING btree (user_id, read, created_at);


--
-- Name: index_notifications_on_user_id_and_source_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_notifications_on_user_id_and_source_key ON public.notifications USING btree (user_id, source_key);


--
-- Name: index_platform_integrations_on_provider_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_platform_integrations_on_provider_key ON public.platform_integrations USING btree (provider_key);


--
-- Name: index_platform_integrations_on_updated_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_platform_integrations_on_updated_by_id ON public.platform_integrations USING btree (updated_by_id);


--
-- Name: index_platform_programs_on_category_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_platform_programs_on_category_id ON public.platform_programs USING btree (category_id);


--
-- Name: index_platform_programs_on_created_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_platform_programs_on_created_by_id ON public.platform_programs USING btree (created_by_id);


--
-- Name: index_platform_resource_accesses_on_platform_resource_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_platform_resource_accesses_on_platform_resource_id ON public.platform_resource_accesses USING btree (platform_resource_id);


--
-- Name: index_platform_resource_accesses_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_platform_resource_accesses_on_user_id ON public.platform_resource_accesses USING btree (user_id);


--
-- Name: index_platform_resource_accesses_on_user_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_platform_resource_accesses_on_user_id_and_created_at ON public.platform_resource_accesses USING btree (user_id, created_at);


--
-- Name: index_platform_resources_on_created_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_platform_resources_on_created_by_id ON public.platform_resources USING btree (created_by_id);


--
-- Name: index_platform_resources_on_platform_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_platform_resources_on_platform_program_id ON public.platform_resources USING btree (platform_program_id);


--
-- Name: index_profiles_on_phone_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_profiles_on_phone_number ON public.profiles USING btree (phone_number);


--
-- Name: index_profiles_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_profiles_on_user_id ON public.profiles USING btree (user_id);


--
-- Name: index_program_goals_on_platform_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_program_goals_on_platform_program_id ON public.program_goals USING btree (platform_program_id);


--
-- Name: index_program_memberships_on_platform_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_program_memberships_on_platform_program_id ON public.program_memberships USING btree (platform_program_id);


--
-- Name: index_program_memberships_on_platform_program_id_and_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_program_memberships_on_platform_program_id_and_user_id ON public.program_memberships USING btree (platform_program_id, user_id);


--
-- Name: index_program_memberships_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_program_memberships_on_user_id ON public.program_memberships USING btree (user_id);


--
-- Name: index_program_mentor_assignments_on_platform_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_program_mentor_assignments_on_platform_program_id ON public.program_mentor_assignments USING btree (platform_program_id);


--
-- Name: index_program_mentor_assignments_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_program_mentor_assignments_on_user_id ON public.program_mentor_assignments USING btree (user_id);


--
-- Name: index_program_mentors_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_program_mentors_unique ON public.program_mentor_assignments USING btree (platform_program_id, user_id);


--
-- Name: index_public_inquiries_on_assignee_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_public_inquiries_on_assignee_id ON public.public_inquiries USING btree (assignee_id);


--
-- Name: index_public_inquiries_on_event_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_public_inquiries_on_event_id ON public.public_inquiries USING btree (event_id);


--
-- Name: index_public_inquiries_on_ip_digest_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_public_inquiries_on_ip_digest_and_created_at ON public.public_inquiries USING btree (ip_digest, created_at);


--
-- Name: index_public_inquiries_on_reference; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_public_inquiries_on_reference ON public.public_inquiries USING btree (reference);


--
-- Name: index_public_inquiries_on_requester_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_public_inquiries_on_requester_id ON public.public_inquiries USING btree (requester_id);


--
-- Name: index_public_inquiries_on_reviewer_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_public_inquiries_on_reviewer_id ON public.public_inquiries USING btree (reviewer_id);


--
-- Name: index_public_inquiries_on_submission_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_public_inquiries_on_submission_key ON public.public_inquiries USING btree (submission_key);


--
-- Name: index_refresh_tokens_on_token; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_refresh_tokens_on_token ON public.refresh_tokens USING btree (token);


--
-- Name: index_report_runs_on_report_schedule_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_report_runs_on_report_schedule_id ON public.report_runs USING btree (report_schedule_id);


--
-- Name: index_report_runs_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_report_runs_on_user_id ON public.report_runs USING btree (user_id);


--
-- Name: index_report_schedules_on_active_and_next_run_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_report_schedules_on_active_and_next_run_at ON public.report_schedules USING btree (active, next_run_at);


--
-- Name: index_report_schedules_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_report_schedules_on_user_id ON public.report_schedules USING btree (user_id);


--
-- Name: index_resource_bookmarks_on_platform_resource_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_bookmarks_on_platform_resource_id ON public.resource_bookmarks USING btree (platform_resource_id);


--
-- Name: index_resource_bookmarks_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_bookmarks_on_user_id ON public.resource_bookmarks USING btree (user_id);


--
-- Name: index_resource_bookmarks_on_user_id_and_platform_resource_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_resource_bookmarks_on_user_id_and_platform_resource_id ON public.resource_bookmarks USING btree (user_id, platform_resource_id);


--
-- Name: index_resource_comment_publication; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_comment_publication ON public.resource_comments USING btree (platform_resource_id, status, created_at);


--
-- Name: index_resource_comment_submissions; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_resource_comment_submissions ON public.resource_comments USING btree (user_id, platform_resource_id, submission_key);


--
-- Name: index_resource_comments_on_platform_resource_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_comments_on_platform_resource_id ON public.resource_comments USING btree (platform_resource_id);


--
-- Name: index_resource_comments_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_comments_on_user_id ON public.resource_comments USING btree (user_id);


--
-- Name: index_resource_contents_on_platform_resource_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_contents_on_platform_resource_id ON public.resource_contents USING btree (platform_resource_id);


--
-- Name: index_resource_feedbacks_on_platform_resource_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_feedbacks_on_platform_resource_id ON public.resource_feedbacks USING btree (platform_resource_id);


--
-- Name: index_resource_feedbacks_on_platform_resource_id_and_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_resource_feedbacks_on_platform_resource_id_and_user_id ON public.resource_feedbacks USING btree (platform_resource_id, user_id);


--
-- Name: index_resource_feedbacks_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_feedbacks_on_user_id ON public.resource_feedbacks USING btree (user_id);


--
-- Name: index_resource_program_shares_on_platform_program_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_program_shares_on_platform_program_id ON public.resource_program_shares USING btree (platform_program_id);


--
-- Name: index_resource_program_shares_on_platform_resource_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_program_shares_on_platform_resource_id ON public.resource_program_shares USING btree (platform_resource_id);


--
-- Name: index_resource_progresses_on_platform_resource_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_progresses_on_platform_resource_id ON public.resource_progresses USING btree (platform_resource_id);


--
-- Name: index_resource_progresses_on_platform_resource_id_and_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_resource_progresses_on_platform_resource_id_and_user_id ON public.resource_progresses USING btree (platform_resource_id, user_id);


--
-- Name: index_resource_progresses_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_progresses_on_user_id ON public.resource_progresses USING btree (user_id);


--
-- Name: index_resource_versions_on_actor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_versions_on_actor_id ON public.resource_versions USING btree (actor_id);


--
-- Name: index_resource_versions_on_platform_resource_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_resource_versions_on_platform_resource_id ON public.resource_versions USING btree (platform_resource_id);


--
-- Name: index_resource_versions_on_platform_resource_id_and_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_resource_versions_on_platform_resource_id_and_number ON public.resource_versions USING btree (platform_resource_id, number);


--
-- Name: index_reviews_on_booking_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_reviews_on_booking_id ON public.reviews USING btree (booking_id);


--
-- Name: index_reviews_on_mentor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_reviews_on_mentor_id ON public.reviews USING btree (mentor_id);


--
-- Name: index_reviews_on_service_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_reviews_on_service_id ON public.reviews USING btree (service_id);


--
-- Name: index_roles_on_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_roles_on_name ON public.roles USING btree (name);


--
-- Name: index_saved_reports_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_saved_reports_on_user_id ON public.saved_reports USING btree (user_id);


--
-- Name: index_services_on_category_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_services_on_category_id ON public.services USING btree (category_id);


--
-- Name: index_services_on_is_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_services_on_is_active ON public.services USING btree (is_active);


--
-- Name: index_services_on_mentor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_services_on_mentor_id ON public.services USING btree (mentor_id);


--
-- Name: index_services_on_price; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_services_on_price ON public.services USING btree (price);


--
-- Name: index_session_asset_accesses_on_session_asset_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_session_asset_accesses_on_session_asset_id ON public.session_asset_accesses USING btree (session_asset_id);


--
-- Name: index_session_asset_accesses_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_session_asset_accesses_on_user_id ON public.session_asset_accesses USING btree (user_id);


--
-- Name: index_session_assets_on_booking_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_session_assets_on_booking_id ON public.session_assets USING btree (booking_id);


--
-- Name: index_session_feedbacks_on_booking_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_session_feedbacks_on_booking_id ON public.session_feedbacks USING btree (booking_id);


--
-- Name: index_session_feedbacks_on_booking_id_and_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_session_feedbacks_on_booking_id_and_user_id ON public.session_feedbacks USING btree (booking_id, user_id);


--
-- Name: index_session_feedbacks_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_session_feedbacks_on_user_id ON public.session_feedbacks USING btree (user_id);


--
-- Name: index_session_notes_on_author_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_session_notes_on_author_id ON public.session_notes USING btree (author_id);


--
-- Name: index_session_notes_on_booking_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_session_notes_on_booking_id ON public.session_notes USING btree (booking_id);


--
-- Name: index_skills_on_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_skills_on_name ON public.skills USING btree (name);


--
-- Name: index_solid_queue_batch_executions_on_batch_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_batch_executions_on_batch_id ON public.solid_queue_batch_executions USING btree (batch_id);


--
-- Name: index_solid_queue_batch_executions_on_job_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_batch_executions_on_job_id ON public.solid_queue_batch_executions USING btree (job_id);


--
-- Name: index_solid_queue_batches_on_active_job_batch_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_batches_on_active_job_batch_id ON public.solid_queue_batches USING btree (active_job_batch_id);


--
-- Name: index_solid_queue_batches_on_finished_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_batches_on_finished_at ON public.solid_queue_batches USING btree (finished_at);


--
-- Name: index_solid_queue_blocked_executions_for_maintenance; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_blocked_executions_for_maintenance ON public.solid_queue_blocked_executions USING btree (expires_at, concurrency_key);


--
-- Name: index_solid_queue_blocked_executions_for_release; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_blocked_executions_for_release ON public.solid_queue_blocked_executions USING btree (concurrency_key, priority, job_id);


--
-- Name: index_solid_queue_blocked_executions_on_job_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_blocked_executions_on_job_id ON public.solid_queue_blocked_executions USING btree (job_id);


--
-- Name: index_solid_queue_claimed_executions_on_job_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_claimed_executions_on_job_id ON public.solid_queue_claimed_executions USING btree (job_id);


--
-- Name: index_solid_queue_claimed_executions_on_process_id_and_job_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_claimed_executions_on_process_id_and_job_id ON public.solid_queue_claimed_executions USING btree (process_id, job_id);


--
-- Name: index_solid_queue_dispatch_all; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_dispatch_all ON public.solid_queue_scheduled_executions USING btree (scheduled_at, priority, job_id);


--
-- Name: index_solid_queue_failed_executions_on_job_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_failed_executions_on_job_id ON public.solid_queue_failed_executions USING btree (job_id);


--
-- Name: index_solid_queue_jobs_for_alerting; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_jobs_for_alerting ON public.solid_queue_jobs USING btree (scheduled_at, finished_at);


--
-- Name: index_solid_queue_jobs_for_filtering; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_jobs_for_filtering ON public.solid_queue_jobs USING btree (queue_name, finished_at);


--
-- Name: index_solid_queue_jobs_on_active_job_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_jobs_on_active_job_id ON public.solid_queue_jobs USING btree (active_job_id);


--
-- Name: index_solid_queue_jobs_on_batch_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_jobs_on_batch_id ON public.solid_queue_jobs USING btree (batch_id);


--
-- Name: index_solid_queue_jobs_on_class_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_jobs_on_class_name ON public.solid_queue_jobs USING btree (class_name);


--
-- Name: index_solid_queue_jobs_on_finished_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_jobs_on_finished_at ON public.solid_queue_jobs USING btree (finished_at);


--
-- Name: index_solid_queue_pauses_on_queue_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_pauses_on_queue_name ON public.solid_queue_pauses USING btree (queue_name);


--
-- Name: index_solid_queue_poll_all; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_poll_all ON public.solid_queue_ready_executions USING btree (priority, job_id);


--
-- Name: index_solid_queue_poll_by_queue; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_poll_by_queue ON public.solid_queue_ready_executions USING btree (queue_name, priority, job_id);


--
-- Name: index_solid_queue_processes_on_last_heartbeat_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_processes_on_last_heartbeat_at ON public.solid_queue_processes USING btree (last_heartbeat_at);


--
-- Name: index_solid_queue_processes_on_name_and_supervisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_processes_on_name_and_supervisor_id ON public.solid_queue_processes USING btree (name, supervisor_id);


--
-- Name: index_solid_queue_processes_on_supervisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_processes_on_supervisor_id ON public.solid_queue_processes USING btree (supervisor_id);


--
-- Name: index_solid_queue_ready_executions_on_job_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_ready_executions_on_job_id ON public.solid_queue_ready_executions USING btree (job_id);


--
-- Name: index_solid_queue_recurring_executions_on_job_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_recurring_executions_on_job_id ON public.solid_queue_recurring_executions USING btree (job_id);


--
-- Name: index_solid_queue_recurring_executions_on_task_key_and_run_at; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_recurring_executions_on_task_key_and_run_at ON public.solid_queue_recurring_executions USING btree (task_key, run_at);


--
-- Name: index_solid_queue_recurring_tasks_on_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_recurring_tasks_on_key ON public.solid_queue_recurring_tasks USING btree (key);


--
-- Name: index_solid_queue_recurring_tasks_on_static; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_recurring_tasks_on_static ON public.solid_queue_recurring_tasks USING btree (static);


--
-- Name: index_solid_queue_scheduled_executions_on_job_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_scheduled_executions_on_job_id ON public.solid_queue_scheduled_executions USING btree (job_id);


--
-- Name: index_solid_queue_semaphores_on_expires_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_semaphores_on_expires_at ON public.solid_queue_semaphores USING btree (expires_at);


--
-- Name: index_solid_queue_semaphores_on_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_solid_queue_semaphores_on_key ON public.solid_queue_semaphores USING btree (key);


--
-- Name: index_solid_queue_semaphores_on_key_and_value; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_solid_queue_semaphores_on_key_and_value ON public.solid_queue_semaphores USING btree (key, value);


--
-- Name: index_system_setting_audits_on_actor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_system_setting_audits_on_actor_id ON public.system_setting_audits USING btree (actor_id);


--
-- Name: index_system_setting_snapshots_on_created_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_system_setting_snapshots_on_created_by_id ON public.system_setting_snapshots USING btree (created_by_id);


--
-- Name: index_system_settings_on_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_system_settings_on_key ON public.system_settings USING btree (key);


--
-- Name: index_system_settings_on_updated_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_system_settings_on_updated_by_id ON public.system_settings USING btree (updated_by_id);


--
-- Name: index_user_role_assignments_on_role_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_user_role_assignments_on_role_id ON public.user_role_assignments USING btree (role_id);


--
-- Name: index_user_role_assignments_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_user_role_assignments_on_user_id ON public.user_role_assignments USING btree (user_id);


--
-- Name: index_user_role_assignments_on_user_id_and_role_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_user_role_assignments_on_user_id_and_role_id ON public.user_role_assignments USING btree (user_id, role_id);


--
-- Name: index_users_on_email; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_email ON public.users USING btree (email);


--
-- Name: index_users_on_phone_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_phone_number ON public.users USING btree (phone_number);


--
-- Name: one_active_achievement_per_learner; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX one_active_achievement_per_learner ON public.achievement_awards USING btree (achievement_definition_id, user_id) WHERE (revoked_at IS NULL);


--
-- Name: resource_program_share_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX resource_program_share_unique ON public.resource_program_shares USING btree (platform_resource_id, platform_program_id);


--
-- Name: unique_achievement_goal_link; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX unique_achievement_goal_link ON public.achievement_goal_links USING btree (achievement_key, mentee_goal_id);


--
-- Name: unique_scheduled_report_run; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX unique_scheduled_report_run ON public.report_runs USING btree (report_schedule_id, scheduled_for);


--
-- Name: billing_ledger_transactions billing_balance; Type: TRIGGER; Schema: public; Owner: -
--

CREATE CONSTRAINT TRIGGER billing_balance AFTER INSERT ON public.billing_ledger_transactions DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.billing_balanced();


--
-- Name: billing_ledger_entries billing_entry_creation; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER billing_entry_creation BEFORE INSERT ON public.billing_ledger_entries FOR EACH ROW EXECUTE FUNCTION public.billing_entry_insertion();


--
-- Name: billing_audit_logs billing_immutable_audits; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER billing_immutable_audits BEFORE DELETE OR UPDATE ON public.billing_audit_logs FOR EACH ROW EXECUTE FUNCTION public.billing_immutable();


--
-- Name: billing_documents billing_immutable_documents; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER billing_immutable_documents BEFORE DELETE OR UPDATE ON public.billing_documents FOR EACH ROW EXECUTE FUNCTION public.billing_immutable();


--
-- Name: billing_ledger_entries billing_immutable_ledger; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER billing_immutable_ledger BEFORE DELETE OR UPDATE ON public.billing_ledger_entries FOR EACH ROW EXECUTE FUNCTION public.billing_immutable();


--
-- Name: billing_ledger_transactions billing_immutable_transactions; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER billing_immutable_transactions BEFORE DELETE OR UPDATE ON public.billing_ledger_transactions FOR EACH ROW EXECUTE FUNCTION public.billing_immutable();


--
-- Name: billing_orders billing_order_no_delete; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER billing_order_no_delete BEFORE DELETE ON public.billing_orders FOR EACH ROW EXECUTE FUNCTION public.billing_no_delete();


--
-- Name: billing_orders billing_order_snapshot; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER billing_order_snapshot BEFORE UPDATE ON public.billing_orders FOR EACH ROW EXECUTE FUNCTION public.billing_fixed_price();


--
-- Name: billing_payment_attempts billing_payment_no_delete; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER billing_payment_no_delete BEFORE DELETE ON public.billing_payment_attempts FOR EACH ROW EXECUTE FUNCTION public.billing_no_delete();


--
-- Name: billing_prices billing_price_no_delete; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER billing_price_no_delete BEFORE DELETE ON public.billing_prices FOR EACH ROW EXECUTE FUNCTION public.billing_no_delete();


--
-- Name: billing_prices fk_rails_04c952aec9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_prices
    ADD CONSTRAINT fk_rails_04c952aec9 FOREIGN KEY (plan_id) REFERENCES public.billing_plans(id);


--
-- Name: billing_orders fk_rails_061d77235c; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_orders
    ADD CONSTRAINT fk_rails_061d77235c FOREIGN KEY (provider_id) REFERENCES public.users(id);


--
-- Name: event_feedbacks fk_rails_09694430dc; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_feedbacks
    ADD CONSTRAINT fk_rails_09694430dc FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: goal_progress_events fk_rails_0b6d9cefc8; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_progress_events
    ADD CONSTRAINT fk_rails_0b6d9cefc8 FOREIGN KEY (mentee_goal_id) REFERENCES public.mentee_goals(id);


--
-- Name: mentee_goals fk_rails_0e37a9950f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentee_goals
    ADD CONSTRAINT fk_rails_0e37a9950f FOREIGN KEY (platform_program_id) REFERENCES public.platform_programs(id) ON DELETE SET NULL;


--
-- Name: bookings fk_rails_0eb68fcb6d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT fk_rails_0eb68fcb6d FOREIGN KEY (mentee_id) REFERENCES public.users(id);


--
-- Name: user_role_assignments fk_rails_15a4a509c9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_role_assignments
    ADD CONSTRAINT fk_rails_15a4a509c9 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: resource_program_shares fk_rails_1624610e55; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_program_shares
    ADD CONSTRAINT fk_rails_1624610e55 FOREIGN KEY (platform_program_id) REFERENCES public.platform_programs(id) ON DELETE CASCADE;


--
-- Name: event_suggestions fk_rails_166a138bf9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_suggestions
    ADD CONSTRAINT fk_rails_166a138bf9 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: bookings fk_rails_1707d5de0d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT fk_rails_1707d5de0d FOREIGN KEY (service_id) REFERENCES public.services(id);


--
-- Name: achievement_goal_links fk_rails_177fce1c65; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_goal_links
    ADD CONSTRAINT fk_rails_177fce1c65 FOREIGN KEY (mentee_goal_id) REFERENCES public.mentee_goals(id);


--
-- Name: user_role_assignments fk_rails_178075bef8; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_role_assignments
    ADD CONSTRAINT fk_rails_178075bef8 FOREIGN KEY (role_id) REFERENCES public.roles(id);


--
-- Name: billing_documents fk_rails_18161bd479; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_documents
    ADD CONSTRAINT fk_rails_18161bd479 FOREIGN KEY (order_id) REFERENCES public.billing_orders(id);


--
-- Name: mentor_goals fk_rails_1855f0ef55; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_goals
    ADD CONSTRAINT fk_rails_1855f0ef55 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: event_agenda_items fk_rails_19b76892ab; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_agenda_items
    ADD CONSTRAINT fk_rails_19b76892ab FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: platform_resources fk_rails_1daf3a611a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_resources
    ADD CONSTRAINT fk_rails_1daf3a611a FOREIGN KEY (created_by_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: mentee_profiles fk_rails_1e9a3bb661; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentee_profiles
    ADD CONSTRAINT fk_rails_1e9a3bb661 FOREIGN KEY (assigned_mentor_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: goal_updates fk_rails_1ef7b548c1; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_updates
    ADD CONSTRAINT fk_rails_1ef7b548c1 FOREIGN KEY (mentor_goal_id) REFERENCES public.mentor_goals(id);


--
-- Name: inquiry_entries fk_rails_207c639b98; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.inquiry_entries
    ADD CONSTRAINT fk_rails_207c639b98 FOREIGN KEY (public_inquiry_id) REFERENCES public.public_inquiries(id);


--
-- Name: event_registrations fk_rails_23148f43c2; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_registrations
    ADD CONSTRAINT fk_rails_23148f43c2 FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: goal_progress_events fk_rails_246a812135; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_progress_events
    ADD CONSTRAINT fk_rails_246a812135 FOREIGN KEY (program_goal_id) REFERENCES public.program_goals(id);


--
-- Name: refresh_tokens fk_rails_279e9a0091; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.refresh_tokens
    ADD CONSTRAINT fk_rails_279e9a0091 FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: mentor_applications fk_rails_28a31b36e5; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_applications
    ADD CONSTRAINT fk_rails_28a31b36e5 FOREIGN KEY (reviewed_by_id) REFERENCES public.users(id);


--
-- Name: goal_attachments fk_rails_29220b4289; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_attachments
    ADD CONSTRAINT fk_rails_29220b4289 FOREIGN KEY (mentee_goal_id) REFERENCES public.mentee_goals(id);


--
-- Name: achievement_awards fk_rails_2ce69eb69c; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_awards
    ADD CONSTRAINT fk_rails_2ce69eb69c FOREIGN KEY (platform_program_id) REFERENCES public.platform_programs(id);


--
-- Name: mentor_goals fk_rails_2d47cdc471; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_goals
    ADD CONSTRAINT fk_rails_2d47cdc471 FOREIGN KEY (platform_program_id) REFERENCES public.platform_programs(id) ON DELETE SET NULL;


--
-- Name: goal_updates fk_rails_30a2abee39; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_updates
    ADD CONSTRAINT fk_rails_30a2abee39 FOREIGN KEY (author_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: solid_queue_recurring_executions fk_rails_318a5533ed; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_recurring_executions
    ADD CONSTRAINT fk_rails_318a5533ed FOREIGN KEY (job_id) REFERENCES public.solid_queue_jobs(id) ON DELETE CASCADE;


--
-- Name: billing_commission_rules fk_rails_32d38b868d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_commission_rules
    ADD CONSTRAINT fk_rails_32d38b868d FOREIGN KEY (created_by_id) REFERENCES public.users(id);


--
-- Name: resource_feedbacks fk_rails_337f610c64; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_feedbacks
    ADD CONSTRAINT fk_rails_337f610c64 FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: public_inquiries fk_rails_3578a4758a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.public_inquiries
    ADD CONSTRAINT fk_rails_3578a4758a FOREIGN KEY (assignee_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: mentee_profiles fk_rails_3900ec6f45; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentee_profiles
    ADD CONSTRAINT fk_rails_3900ec6f45 FOREIGN KEY (primary_program_id) REFERENCES public.platform_programs(id) ON DELETE SET NULL;


--
-- Name: solid_queue_failed_executions fk_rails_39bbc7a631; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_failed_executions
    ADD CONSTRAINT fk_rails_39bbc7a631 FOREIGN KEY (job_id) REFERENCES public.solid_queue_jobs(id) ON DELETE CASCADE;


--
-- Name: session_notes fk_rails_39e6058ec2; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_notes
    ADD CONSTRAINT fk_rails_39e6058ec2 FOREIGN KEY (author_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: system_setting_audits fk_rails_3b283a1880; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_setting_audits
    ADD CONSTRAINT fk_rails_3b283a1880 FOREIGN KEY (actor_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: program_memberships fk_rails_3cc74cd6b0; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.program_memberships
    ADD CONSTRAINT fk_rails_3cc74cd6b0 FOREIGN KEY (platform_program_id) REFERENCES public.platform_programs(id);


--
-- Name: conversations fk_rails_3de4dc62d6; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.conversations
    ADD CONSTRAINT fk_rails_3de4dc62d6 FOREIGN KEY (platform_program_id) REFERENCES public.platform_programs(id);


--
-- Name: mentor_applications fk_rails_3eac97635d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_applications
    ADD CONSTRAINT fk_rails_3eac97635d FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: resource_comments fk_rails_3f339a51fd; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_comments
    ADD CONSTRAINT fk_rails_3f339a51fd FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: availability_slots fk_rails_41ede1cb48; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.availability_slots
    ADD CONSTRAINT fk_rails_41ede1cb48 FOREIGN KEY (mentor_id) REFERENCES public.users(id);


--
-- Name: program_mentor_assignments fk_rails_43b94e4b7f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.program_mentor_assignments
    ADD CONSTRAINT fk_rails_43b94e4b7f FOREIGN KEY (platform_program_id) REFERENCES public.platform_programs(id) ON DELETE CASCADE;


--
-- Name: session_notes fk_rails_44271ede76; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_notes
    ADD CONSTRAINT fk_rails_44271ede76 FOREIGN KEY (booking_id) REFERENCES public.bookings(id) ON DELETE CASCADE;


--
-- Name: achievement_awards fk_rails_443ebeeb1b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_awards
    ADD CONSTRAINT fk_rails_443ebeeb1b FOREIGN KEY (achievement_definition_id) REFERENCES public.achievement_definitions(id);


--
-- Name: session_feedbacks fk_rails_44c790c958; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_feedbacks
    ADD CONSTRAINT fk_rails_44c790c958 FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: mentee_profiles fk_rails_44f06ce4f7; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentee_profiles
    ADD CONSTRAINT fk_rails_44f06ce4f7 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: learning_enrollments fk_rails_45e1275d84; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.learning_enrollments
    ADD CONSTRAINT fk_rails_45e1275d84 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: report_runs fk_rails_45e64bd342; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.report_runs
    ADD CONSTRAINT fk_rails_45e64bd342 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: report_schedules fk_rails_46725d42b2; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.report_schedules
    ADD CONSTRAINT fk_rails_46725d42b2 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: public_inquiries fk_rails_4729fc5b55; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.public_inquiries
    ADD CONSTRAINT fk_rails_4729fc5b55 FOREIGN KEY (requester_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: billing_payment_attempts fk_rails_47f236a36d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_payment_attempts
    ADD CONSTRAINT fk_rails_47f236a36d FOREIGN KEY (order_id) REFERENCES public.billing_orders(id);


--
-- Name: platform_integrations fk_rails_49c6641a4b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_integrations
    ADD CONSTRAINT fk_rails_49c6641a4b FOREIGN KEY (updated_by_id) REFERENCES public.users(id);


--
-- Name: resource_versions fk_rails_4ace6a55a3; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_versions
    ADD CONSTRAINT fk_rails_4ace6a55a3 FOREIGN KEY (actor_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: solid_queue_blocked_executions fk_rails_4cd34e2228; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_blocked_executions
    ADD CONSTRAINT fk_rails_4cd34e2228 FOREIGN KEY (job_id) REFERENCES public.solid_queue_jobs(id) ON DELETE CASCADE;


--
-- Name: email_preferences fk_rails_4d00725b8f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_preferences
    ADD CONSTRAINT fk_rails_4d00725b8f FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: billing_earnings fk_rails_4d9683b46f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_earnings
    ADD CONSTRAINT fk_rails_4d9683b46f FOREIGN KEY (order_id) REFERENCES public.billing_orders(id);


--
-- Name: billing_payout_methods fk_rails_4d9a28af38; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_payout_methods
    ADD CONSTRAINT fk_rails_4d9a28af38 FOREIGN KEY (verified_by_id) REFERENCES public.users(id);


--
-- Name: bookings fk_rails_4dfe09c9ab; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT fk_rails_4dfe09c9ab FOREIGN KEY (session_category_id) REFERENCES public.categories(id);


--
-- Name: booking_participants fk_rails_4e301d186b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_participants
    ADD CONSTRAINT fk_rails_4e301d186b FOREIGN KEY (booking_id) REFERENCES public.bookings(id) ON DELETE CASCADE;


--
-- Name: goal_attachments fk_rails_51924dbab7; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_attachments
    ADD CONSTRAINT fk_rails_51924dbab7 FOREIGN KEY (program_goal_id) REFERENCES public.program_goals(id);


--
-- Name: session_asset_accesses fk_rails_5261f125e9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_asset_accesses
    ADD CONSTRAINT fk_rails_5261f125e9 FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: learning_lesson_completions fk_rails_567b95c0bf; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.learning_lesson_completions
    ADD CONSTRAINT fk_rails_567b95c0bf FOREIGN KEY (learning_enrollment_id) REFERENCES public.learning_enrollments(id);


--
-- Name: achievement_awards fk_rails_569527d950; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_awards
    ADD CONSTRAINT fk_rails_569527d950 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: session_assets fk_rails_56e1cf51de; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_assets
    ADD CONSTRAINT fk_rails_56e1cf51de FOREIGN KEY (booking_id) REFERENCES public.bookings(id) ON DELETE CASCADE;


--
-- Name: goal_milestones fk_rails_591db7b137; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_milestones
    ADD CONSTRAINT fk_rails_591db7b137 FOREIGN KEY (mentee_goal_id) REFERENCES public.mentee_goals(id);


--
-- Name: services fk_rails_5a36fd9326; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.services
    ADD CONSTRAINT fk_rails_5a36fd9326 FOREIGN KEY (category_id) REFERENCES public.categories(id);


--
-- Name: session_asset_accesses fk_rails_5bedc11210; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_asset_accesses
    ADD CONSTRAINT fk_rails_5bedc11210 FOREIGN KEY (session_asset_id) REFERENCES public.session_assets(id) ON DELETE CASCADE;


--
-- Name: billing_authorizations fk_rails_5c09009917; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_authorizations
    ADD CONSTRAINT fk_rails_5c09009917 FOREIGN KEY (payer_id) REFERENCES public.users(id);


--
-- Name: billing_payout_methods fk_rails_5e0becfcb2; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_payout_methods
    ADD CONSTRAINT fk_rails_5e0becfcb2 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: booking_participants fk_rails_5e184e9949; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_participants
    ADD CONSTRAINT fk_rails_5e184e9949 FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: mentor_bookmarks fk_rails_5ed1febb74; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_bookmarks
    ADD CONSTRAINT fk_rails_5ed1febb74 FOREIGN KEY (mentor_id) REFERENCES public.users(id);


--
-- Name: public_inquiries fk_rails_5f30c4d5a2; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.public_inquiries
    ADD CONSTRAINT fk_rails_5f30c4d5a2 FOREIGN KEY (reviewer_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: billing_subscriptions fk_rails_5f8c2078ee; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_subscriptions
    ADD CONSTRAINT fk_rails_5f8c2078ee FOREIGN KEY (beneficiary_id) REFERENCES public.users(id);


--
-- Name: chat_messages fk_rails_6223514182; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.chat_messages
    ADD CONSTRAINT fk_rails_6223514182 FOREIGN KEY (sender_id) REFERENCES public.users(id);


--
-- Name: billing_requests fk_rails_6398002797; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_requests
    ADD CONSTRAINT fk_rails_6398002797 FOREIGN KEY (order_id) REFERENCES public.billing_orders(id);


--
-- Name: users fk_rails_642f17018b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT fk_rails_642f17018b FOREIGN KEY (role_id) REFERENCES public.roles(id);


--
-- Name: conversations fk_rails_6628930210; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.conversations
    ADD CONSTRAINT fk_rails_6628930210 FOREIGN KEY (creator_id) REFERENCES public.users(id);


--
-- Name: conversation_memberships fk_rails_67a38991f3; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.conversation_memberships
    ADD CONSTRAINT fk_rails_67a38991f3 FOREIGN KEY (conversation_id) REFERENCES public.conversations(id);


--
-- Name: integration_definitions fk_rails_68a9a45894; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.integration_definitions
    ADD CONSTRAINT fk_rails_68a9a45894 FOREIGN KEY (updated_by_id) REFERENCES public.users(id);


--
-- Name: billing_ledger_entries fk_rails_68d21b3717; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_ledger_entries
    ADD CONSTRAINT fk_rails_68d21b3717 FOREIGN KEY (owner_id) REFERENCES public.users(id);


--
-- Name: resource_progresses fk_rails_695268f62c; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_progresses
    ADD CONSTRAINT fk_rails_695268f62c FOREIGN KEY (platform_resource_id) REFERENCES public.platform_resources(id) ON DELETE CASCADE;


--
-- Name: services fk_rails_6b78456fe0; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.services
    ADD CONSTRAINT fk_rails_6b78456fe0 FOREIGN KEY (mentor_id) REFERENCES public.users(id);


--
-- Name: reviews fk_rails_6c5f7b3117; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT fk_rails_6c5f7b3117 FOREIGN KEY (mentor_id) REFERENCES public.users(id);


--
-- Name: bookings fk_rails_6cd046b7da; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT fk_rails_6cd046b7da FOREIGN KEY (mentor_id) REFERENCES public.users(id);


--
-- Name: achievement_awards fk_rails_6dfce38c6e; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_awards
    ADD CONSTRAINT fk_rails_6dfce38c6e FOREIGN KEY (issuer_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: chat_messages fk_rails_6ede0d6992; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.chat_messages
    ADD CONSTRAINT fk_rails_6ede0d6992 FOREIGN KEY (conversation_id) REFERENCES public.conversations(id);


--
-- Name: resource_feedbacks fk_rails_72ea337c9f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_feedbacks
    ADD CONSTRAINT fk_rails_72ea337c9f FOREIGN KEY (platform_resource_id) REFERENCES public.platform_resources(id) ON DELETE CASCADE;


--
-- Name: mentor_skills fk_rails_778001d992; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_skills
    ADD CONSTRAINT fk_rails_778001d992 FOREIGN KEY (skill_id) REFERENCES public.skills(id);


--
-- Name: achievement_criteria fk_rails_78bda68d88; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_criteria
    ADD CONSTRAINT fk_rails_78bda68d88 FOREIGN KEY (achievement_award_id) REFERENCES public.achievement_awards(id);


--
-- Name: mentor_bookmarks fk_rails_79d5b1fb1b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_bookmarks
    ADD CONSTRAINT fk_rails_79d5b1fb1b FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: messaging_blocks fk_rails_7c55e39a2c; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.messaging_blocks
    ADD CONSTRAINT fk_rails_7c55e39a2c FOREIGN KEY (blocker_id) REFERENCES public.users(id);


--
-- Name: solid_queue_batch_executions fk_rails_7c5e073422; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_batch_executions
    ADD CONSTRAINT fk_rails_7c5e073422 FOREIGN KEY (batch_id) REFERENCES public.solid_queue_batches(id) ON DELETE CASCADE;


--
-- Name: billing_authorizations fk_rails_7cb7956324; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_authorizations
    ADD CONSTRAINT fk_rails_7cb7956324 FOREIGN KEY (beneficiary_id) REFERENCES public.users(id);


--
-- Name: system_settings fk_rails_7ee09e9d49; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_settings
    ADD CONSTRAINT fk_rails_7ee09e9d49 FOREIGN KEY (updated_by_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: system_setting_snapshots fk_rails_80003d8a39; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_setting_snapshots
    ADD CONSTRAINT fk_rails_80003d8a39 FOREIGN KEY (created_by_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: solid_queue_ready_executions fk_rails_81fcbd66af; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_ready_executions
    ADD CONSTRAINT fk_rails_81fcbd66af FOREIGN KEY (job_id) REFERENCES public.solid_queue_jobs(id) ON DELETE CASCADE;


--
-- Name: categories fk_rails_82f48f7407; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT fk_rails_82f48f7407 FOREIGN KEY (parent_id) REFERENCES public.categories(id) ON DELETE SET NULL;


--
-- Name: billing_gateway_events fk_rails_857c14767d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_gateway_events
    ADD CONSTRAINT fk_rails_857c14767d FOREIGN KEY (payment_attempt_id) REFERENCES public.billing_payment_attempts(id);


--
-- Name: mentee_goals fk_rails_8bce9aacfe; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentee_goals
    ADD CONSTRAINT fk_rails_8bce9aacfe FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: event_feedbacks fk_rails_8e608277ea; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_feedbacks
    ADD CONSTRAINT fk_rails_8e608277ea FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: learning_certificates fk_rails_8f65d4e48b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.learning_certificates
    ADD CONSTRAINT fk_rails_8f65d4e48b FOREIGN KEY (learning_enrollment_id) REFERENCES public.learning_enrollments(id);


--
-- Name: events fk_rails_91125650cd; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT fk_rails_91125650cd FOREIGN KEY (organizer_id) REFERENCES public.users(id);


--
-- Name: email_deliveries fk_rails_9263875cd4; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_deliveries
    ADD CONSTRAINT fk_rails_9263875cd4 FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: platform_resources fk_rails_93343ca6d3; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_resources
    ADD CONSTRAINT fk_rails_93343ca6d3 FOREIGN KEY (platform_program_id) REFERENCES public.platform_programs(id);


--
-- Name: goal_milestones fk_rails_9395ad3562; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_milestones
    ADD CONSTRAINT fk_rails_9395ad3562 FOREIGN KEY (program_goal_id) REFERENCES public.program_goals(id);


--
-- Name: notification_preferences fk_rails_9503aade25; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_preferences
    ADD CONSTRAINT fk_rails_9503aade25 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: bookings fk_rails_9508288b8c; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT fk_rails_9508288b8c FOREIGN KEY (platform_program_id) REFERENCES public.platform_programs(id);


--
-- Name: resource_contents fk_rails_98318d06e1; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_contents
    ADD CONSTRAINT fk_rails_98318d06e1 FOREIGN KEY (platform_resource_id) REFERENCES public.platform_resources(id) ON DELETE CASCADE;


--
-- Name: resource_comments fk_rails_987017c59a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_comments
    ADD CONSTRAINT fk_rails_987017c59a FOREIGN KEY (platform_resource_id) REFERENCES public.platform_resources(id);


--
-- Name: platform_programs fk_rails_98b8bf08ea; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_programs
    ADD CONSTRAINT fk_rails_98b8bf08ea FOREIGN KEY (category_id) REFERENCES public.categories(id) ON DELETE SET NULL;


--
-- Name: active_storage_variant_records fk_rails_993965df05; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_variant_records
    ADD CONSTRAINT fk_rails_993965df05 FOREIGN KEY (blob_id) REFERENCES public.active_storage_blobs(id);


--
-- Name: mentor_profiles fk_rails_9a3e3e5b86; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_profiles
    ADD CONSTRAINT fk_rails_9a3e3e5b86 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: solid_queue_claimed_executions fk_rails_9cfe4d4944; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_claimed_executions
    ADD CONSTRAINT fk_rails_9cfe4d4944 FOREIGN KEY (job_id) REFERENCES public.solid_queue_jobs(id) ON DELETE CASCADE;


--
-- Name: event_registrations fk_rails_9d37217e35; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_registrations
    ADD CONSTRAINT fk_rails_9d37217e35 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: saved_reports fk_rails_9f4ebdc617; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_reports
    ADD CONSTRAINT fk_rails_9f4ebdc617 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: billing_requests fk_rails_a1cda9fab7; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_requests
    ADD CONSTRAINT fk_rails_a1cda9fab7 FOREIGN KEY (approver_id) REFERENCES public.users(id);


--
-- Name: email_webhook_events fk_rails_a353f1efec; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_webhook_events
    ADD CONSTRAINT fk_rails_a353f1efec FOREIGN KEY (email_delivery_id) REFERENCES public.email_deliveries(id) ON DELETE SET NULL;


--
-- Name: administration_audits fk_rails_a4ab7d04d9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.administration_audits
    ADD CONSTRAINT fk_rails_a4ab7d04d9 FOREIGN KEY (actor_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: reviews fk_rails_ad64ae3630; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT fk_rails_ad64ae3630 FOREIGN KEY (service_id) REFERENCES public.services(id);


--
-- Name: public_inquiries fk_rails_ae9ec3aef3; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.public_inquiries
    ADD CONSTRAINT fk_rails_ae9ec3aef3 FOREIGN KEY (event_id) REFERENCES public.events(id) ON DELETE SET NULL;


--
-- Name: achievement_notes fk_rails_af1062e21a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.achievement_notes
    ADD CONSTRAINT fk_rails_af1062e21a FOREIGN KEY (author_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: billing_audit_logs fk_rails_b008874b8d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_audit_logs
    ADD CONSTRAINT fk_rails_b008874b8d FOREIGN KEY (actor_id) REFERENCES public.users(id);


--
-- Name: notifications fk_rails_b080fb4855; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT fk_rails_b080fb4855 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: goal_milestones fk_rails_b41cf265d0; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_milestones
    ADD CONSTRAINT fk_rails_b41cf265d0 FOREIGN KEY (mentor_goal_id) REFERENCES public.mentor_goals(id);


--
-- Name: billing_subscriptions fk_rails_b5394a4895; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_subscriptions
    ADD CONSTRAINT fk_rails_b5394a4895 FOREIGN KEY (plan_id) REFERENCES public.billing_plans(id);


--
-- Name: inquiry_entries fk_rails_b54c43e6d6; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.inquiry_entries
    ADD CONSTRAINT fk_rails_b54c43e6d6 FOREIGN KEY (author_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: program_memberships fk_rails_b7469a5f30; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.program_memberships
    ADD CONSTRAINT fk_rails_b7469a5f30 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: session_feedbacks fk_rails_b92821cdd9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.session_feedbacks
    ADD CONSTRAINT fk_rails_b92821cdd9 FOREIGN KEY (booking_id) REFERENCES public.bookings(id) ON DELETE CASCADE;


--
-- Name: event_materials fk_rails_ba690d9314; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_materials
    ADD CONSTRAINT fk_rails_ba690d9314 FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: reviews fk_rails_ba7db97e35; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT fk_rails_ba7db97e35 FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: goal_attachments fk_rails_baf6e04e70; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_attachments
    ADD CONSTRAINT fk_rails_baf6e04e70 FOREIGN KEY (author_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: resource_bookmarks fk_rails_bb0fbad91a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_bookmarks
    ADD CONSTRAINT fk_rails_bb0fbad91a FOREIGN KEY (platform_resource_id) REFERENCES public.platform_resources(id);


--
-- Name: event_speakers fk_rails_bb4ea4c24a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_speakers
    ADD CONSTRAINT fk_rails_bb4ea4c24a FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: solid_queue_batch_executions fk_rails_bc9f981155; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_batch_executions
    ADD CONSTRAINT fk_rails_bc9f981155 FOREIGN KEY (job_id) REFERENCES public.solid_queue_jobs(id) ON DELETE CASCADE;


--
-- Name: goal_progress_events fk_rails_bd8eb5e3af; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_progress_events
    ADD CONSTRAINT fk_rails_bd8eb5e3af FOREIGN KEY (mentor_goal_id) REFERENCES public.mentor_goals(id);


--
-- Name: billing_orders fk_rails_bdbd8e432d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_orders
    ADD CONSTRAINT fk_rails_bdbd8e432d FOREIGN KEY (beneficiary_id) REFERENCES public.users(id);


--
-- Name: billing_requests fk_rails_bea7f25d15; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_requests
    ADD CONSTRAINT fk_rails_bea7f25d15 FOREIGN KEY (requester_id) REFERENCES public.users(id);


--
-- Name: conversation_memberships fk_rails_bf988475cc; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.conversation_memberships
    ADD CONSTRAINT fk_rails_bf988475cc FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: active_storage_attachments fk_rails_c3b3935057; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_attachments
    ADD CONSTRAINT fk_rails_c3b3935057 FOREIGN KEY (blob_id) REFERENCES public.active_storage_blobs(id);


--
-- Name: solid_queue_scheduled_executions fk_rails_c4316f352d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solid_queue_scheduled_executions
    ADD CONSTRAINT fk_rails_c4316f352d FOREIGN KEY (job_id) REFERENCES public.solid_queue_jobs(id) ON DELETE CASCADE;


--
-- Name: goal_updates fk_rails_c4a5db68fe; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_updates
    ADD CONSTRAINT fk_rails_c4a5db68fe FOREIGN KEY (mentee_goal_id) REFERENCES public.mentee_goals(id);


--
-- Name: reviews fk_rails_c4d3bd5615; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT fk_rails_c4d3bd5615 FOREIGN KEY (mentee_id) REFERENCES public.users(id);


--
-- Name: message_broadcasts fk_rails_c995b475aa; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.message_broadcasts
    ADD CONSTRAINT fk_rails_c995b475aa FOREIGN KEY (sender_id) REFERENCES public.users(id);


--
-- Name: messaging_preferences fk_rails_d382a2a8de; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.messaging_preferences
    ADD CONSTRAINT fk_rails_d382a2a8de FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: platform_resource_accesses fk_rails_d84b15997e; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_resource_accesses
    ADD CONSTRAINT fk_rails_d84b15997e FOREIGN KEY (platform_resource_id) REFERENCES public.platform_resources(id) ON DELETE CASCADE;


--
-- Name: billing_subscriptions fk_rails_d995b00eba; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_subscriptions
    ADD CONSTRAINT fk_rails_d995b00eba FOREIGN KEY (price_id) REFERENCES public.billing_prices(id);


--
-- Name: billing_ledger_entries fk_rails_db917d6252; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_ledger_entries
    ADD CONSTRAINT fk_rails_db917d6252 FOREIGN KEY (ledger_transaction_id) REFERENCES public.billing_ledger_transactions(id);


--
-- Name: billing_subscriptions fk_rails_dc91d8979b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_subscriptions
    ADD CONSTRAINT fk_rails_dc91d8979b FOREIGN KEY (payer_id) REFERENCES public.users(id);


--
-- Name: billing_earnings fk_rails_dcc8c6b313; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_earnings
    ADD CONSTRAINT fk_rails_dcc8c6b313 FOREIGN KEY (mentor_id) REFERENCES public.users(id);


--
-- Name: billing_authorizations fk_rails_dd0602fdbb; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_authorizations
    ADD CONSTRAINT fk_rails_dd0602fdbb FOREIGN KEY (verified_by_id) REFERENCES public.users(id);


--
-- Name: messaging_blocks fk_rails_dd676717b8; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.messaging_blocks
    ADD CONSTRAINT fk_rails_dd676717b8 FOREIGN KEY (blocked_id) REFERENCES public.users(id);


--
-- Name: goal_attachments fk_rails_dd938287a8; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_attachments
    ADD CONSTRAINT fk_rails_dd938287a8 FOREIGN KEY (mentor_goal_id) REFERENCES public.mentor_goals(id);


--
-- Name: account_settings fk_rails_e382d4202a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.account_settings
    ADD CONSTRAINT fk_rails_e382d4202a FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: profiles fk_rails_e424190865; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT fk_rails_e424190865 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: integration_logs fk_rails_e5196bf92f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.integration_logs
    ADD CONSTRAINT fk_rails_e5196bf92f FOREIGN KEY (actor_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: platform_programs fk_rails_e539fff9a5; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_programs
    ADD CONSTRAINT fk_rails_e539fff9a5 FOREIGN KEY (created_by_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: goal_updates fk_rails_e7318461ea; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.goal_updates
    ADD CONSTRAINT fk_rails_e7318461ea FOREIGN KEY (program_goal_id) REFERENCES public.program_goals(id);


--
-- Name: billing_ledger_transactions fk_rails_e7a8477708; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_ledger_transactions
    ADD CONSTRAINT fk_rails_e7a8477708 FOREIGN KEY (order_id) REFERENCES public.billing_orders(id);


--
-- Name: resource_bookmarks fk_rails_e875a58d48; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_bookmarks
    ADD CONSTRAINT fk_rails_e875a58d48 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: mentor_skills fk_rails_eb51438aae; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentor_skills
    ADD CONSTRAINT fk_rails_eb51438aae FOREIGN KEY (mentor_profile_id) REFERENCES public.mentor_profiles(id);


--
-- Name: resource_versions fk_rails_ed3347a7ae; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_versions
    ADD CONSTRAINT fk_rails_ed3347a7ae FOREIGN KEY (platform_resource_id) REFERENCES public.platform_resources(id) ON DELETE CASCADE;


--
-- Name: program_goals fk_rails_eec4bf959d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.program_goals
    ADD CONSTRAINT fk_rails_eec4bf959d FOREIGN KEY (platform_program_id) REFERENCES public.platform_programs(id);


--
-- Name: events fk_rails_ef9d7285d3; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT fk_rails_ef9d7285d3 FOREIGN KEY (platform_program_id) REFERENCES public.platform_programs(id) ON DELETE SET NULL;


--
-- Name: billing_subscriptions fk_rails_f0bfb02636; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_subscriptions
    ADD CONSTRAINT fk_rails_f0bfb02636 FOREIGN KEY (order_id) REFERENCES public.billing_orders(id);


--
-- Name: mentorship_resources fk_rails_f25fc91350; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mentorship_resources
    ADD CONSTRAINT fk_rails_f25fc91350 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: platform_resource_accesses fk_rails_f2b9e6d240; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_resource_accesses
    ADD CONSTRAINT fk_rails_f2b9e6d240 FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: billing_orders fk_rails_f5e202a709; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_orders
    ADD CONSTRAINT fk_rails_f5e202a709 FOREIGN KEY (payer_id) REFERENCES public.users(id);


--
-- Name: program_mentor_assignments fk_rails_f9d7b057d5; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.program_mentor_assignments
    ADD CONSTRAINT fk_rails_f9d7b057d5 FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: resource_program_shares fk_rails_fa082d708f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_program_shares
    ADD CONSTRAINT fk_rails_fa082d708f FOREIGN KEY (platform_resource_id) REFERENCES public.platform_resources(id) ON DELETE CASCADE;


--
-- Name: resource_progresses fk_rails_fb0bd882fa; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resource_progresses
    ADD CONSTRAINT fk_rails_fb0bd882fa FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: report_runs fk_rails_fc796315fd; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.report_runs
    ADD CONSTRAINT fk_rails_fc796315fd FOREIGN KEY (report_schedule_id) REFERENCES public.report_schedules(id) ON DELETE SET NULL;


--
-- PostgreSQL database dump complete
--

SET search_path TO "$user", public;

INSERT INTO "schema_migrations" (version) VALUES
('20261208000100'),
('20261208000000'),
('20261203000000'),
('20261201000600'),
('20261201000500'),
('20261201000400'),
('20261201000300'),
('20261201000200'),
('20261201000100'),
('20261201000000'),
('20261129010000'),
('20261129000000'),
('20261127000000'),
('20261126000300'),
('20261126000200'),
('20261126000100'),
('20261126000000'),
('20261119030000'),
('20261119020000'),
('20261119010000'),
('20261117020000'),
('20261117010000'),
('20261116010000'),
('20261116000000'),
('20261115010000'),
('20261115000000'),
('20261114010000'),
('20261114000000'),
('20261112000000'),
('20261111060000'),
('20261111050000'),
('20261111040000'),
('20261111030000'),
('20261111020000'),
('20261111010000'),
('20261111000000'),
('20261110060000'),
('20261110050000'),
('20261110040000'),
('20261110030000'),
('20261110020000'),
('20261110010000'),
('20261109080000'),
('20261109070000'),
('20261109060000'),
('20261109050000'),
('20261109040000'),
('20261109030000'),
('20261109020000'),
('20261109010000'),
('20261108030000'),
('20261108020000'),
('20261108010000'),
('20261108000000'),
('20261107050000'),
('20261107040000'),
('20261107030000'),
('20261107020000'),
('20261107010000'),
('20261107000000'),
('20261103063030'),
('20261102180002'),
('20261102180001'),
('20261102180000'),
('20261102175946'),
('20261102175945'),
('20250101000009'),
('20250101000008'),
('20250101000007'),
('20250101000006'),
('20250101000005'),
('20250101000004'),
('20250101000003'),
('20250101000002'),
('20250101000001');

