module EmailWorkerStatus
  UNAVAILABLE={worker_active:false,worker_status:'unavailable'}.freeze

  def self.snapshot
    # A running API can predate the queue dependency, or its tables may not have
    # been migrated yet. Neither condition should break read-only dashboards.
    return UNAVAILABLE.dup unless defined?(::SolidQueue::Process)
    return UNAVAILABLE.dup unless ::SolidQueue::Process.table_exists?

    active=::SolidQueue::Process.where(kind:'Worker').where(last_heartbeat_at:2.minutes.ago..).exists?
    {worker_active:active,worker_status:active ? 'running' : 'not_running'}
  rescue ActiveRecord::ConnectionNotEstablished,ActiveRecord::StatementInvalid
    UNAVAILABLE.dup
  end
end
