require 'test_helper'
require_relative '../support/integration_test_helpers'

class EmailWorkerStatusTest < ActiveSupport::TestCase
  include IntegrationTestHelpers

  test 'missing queue tables are unavailable rather than a missing heartbeat' do
    with_provider_stub(::SolidQueue::Process,:table_exists?,false) do
      assert_equal({worker_active:false,worker_status:'unavailable'},EmailWorkerStatus.snapshot)
    end
  end

  test 'only a recent worker heartbeat is running' do
    ::SolidQueue::Process.delete_all
    assert_equal({worker_active:false,worker_status:'not_running'},EmailWorkerStatus.snapshot)
    worker=::SolidQueue::Process.create!(kind:'Worker',pid:123,name:'email-status-test',last_heartbeat_at:5.minutes.ago)
    assert_not EmailWorkerStatus.snapshot[:worker_active]
    worker.update!(last_heartbeat_at:Time.current)
    assert_equal({worker_active:true,worker_status:'running'},EmailWorkerStatus.snapshot)
  end
end
