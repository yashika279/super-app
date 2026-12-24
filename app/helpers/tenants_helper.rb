module TenantsHelper
  STATUS_STYLES = {
    "pending" => "text-bg-secondary",
    "provisioning" => "text-bg-info",
    "active" => "text-bg-success",
    "suspended" => "text-bg-warning",
    "deactivated" => "text-bg-danger",
    "archived" => "text-bg-light border"
  }.freeze

  # What each status means for the client's store (used in the UI).
  STATUS_MEANINGS = {
    "pending" => "Added here; the store isn't set up yet. Use \"Set up store\" to create it.",
    "provisioning" => "The store's database and owner account are being set up.",
    "active" => "The store is live for customers.",
    "suspended" => "Store temporarily closed (e.g. unpaid invoice); all data is kept.",
    "deactivated" => "Store offline; data is kept and it can be reactivated.",
    "archived" => "Closed for good. This can't be undone."
  }.freeze

  # Button labels for moving *to* a status.
  STATUS_ACTIONS = {
    "active" => "Activate",
    "suspended" => "Suspend",
    "deactivated" => "Deactivate",
    "archived" => "Archive"
  }.freeze

  def tenant_status_badge(status)
    tag.span(status.humanize, class: [ "badge", STATUS_STYLES.fetch(status) ])
  end

  def tenant_status_meaning(status)
    STATUS_MEANINGS.fetch(status)
  end

  def tenant_status_action(status)
    STATUS_ACTIONS.fetch(status, status.humanize)
  end

  # Link to a store, for opening it in a new tab.
  def store_link(hostname)
    scheme = Rails.env.production? ? "https" : "http"
    link_to hostname, "#{scheme}://#{hostname}", target: "_blank", rel: "noopener"
  end
end
