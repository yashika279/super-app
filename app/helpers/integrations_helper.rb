module IntegrationsHelper
  def integration_status_badge(integration)
    if !integration.enabled?
      tag.span("Off", class: "badge text-bg-secondary")
    elsif integration.complete?
      tag.span("On", class: "badge text-bg-success")
    else
      tag.span("Missing keys", class: "badge text-bg-warning")
    end
  end
end
