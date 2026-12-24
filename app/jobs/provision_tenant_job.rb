# Sets up a new tenant's store: the store app creates its database and the
# owner's admin account (StoreClient.provision). Success makes the tenant
# active; failure puts it back to pending with the error as the reason, so
# staff can fix the cause and press "Set up store" again.
class ProvisionTenantJob < ApplicationJob
  queue_as :default

  def perform(tenant)
    return unless tenant.provisioning?

    Current.actor_name = "Provisioning" # actor in the activity log
    steps = StoreClient.provision(tenant)
    Rails.logger.info("[provisioning] #{tenant.slug}: #{steps}")
    tenant.finish_provisioning!
  rescue StoreClient::Error => error
    tenant.reload.provisioning_failed!(error.message) if tenant.reload.provisioning?
  end
end
