namespace :admin_accounts do
  desc 'Grant Super Admin to an existing active account: EMAIL=person@example.com bin/rails admin_accounts:grant_super_admin'
  task grant_super_admin: :environment do
    email = ENV.fetch('EMAIL', '').strip.downcase
    abort 'Provide EMAIL for an existing account.' if email.blank?

    User.transaction do
      user = User.lock.find_by('LOWER(email) = ?', email)
      abort 'Account not found. Register the account before assigning Super Admin.' unless user
      abort 'Account is inactive. Review its status before assigning Super Admin.' unless user.is_active?

      role = Role.all.find { |candidate| candidate.canonical_name == 'superadmin' } || Role.create!(name: 'super_admin')
      UserRoleAssignment.find_or_create_by!(user: user, role: role) unless user.role_id == role.id
      puts "Super Admin access is set for #{user.email}. Sign out and sign in again to refresh permissions."
    end
  end
end
