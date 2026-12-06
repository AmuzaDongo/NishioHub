require 'test_helper'

class Api::V1::EmailWorkerUnavailableTest < ActionDispatch::IntegrationTest
  test 'integrations and communications remain available without the Solid Queue constant' do
    admin=create_user(role:create_role('super_admin'),email:'queue-unavailable@example.test')
    original=Object.const_get(:SolidQueue)
    Object.send(:remove_const,:SolidQueue)
    begin
      get '/api/v1/admin/integrations',headers:auth_headers(admin)
      assert_response :ok
      runtime=response.parsed_body.fetch('items').find{|item|item['key']=='mailtrap'}.fetch('runtime')
      assert_equal false,runtime['worker_active']
      assert_equal 'unavailable',runtime['worker_status']

      get '/api/v1/admin/communications',headers:auth_headers(admin)
      assert_response :ok
      assert_equal false,response.parsed_body.dig('configuration','worker_active')
      assert_equal 'unavailable',response.parsed_body.dig('configuration','worker_status')
    ensure
      Object.const_set(:SolidQueue,original)
    end
  end
end
