module AuditEventsHelper
  ICONS = {
    "tenant" => "shop", "domain" => "globe2", "integration" => "plug",
    "auth" => "person-check", "staff" => "terminal", "api_client" => "key"
  }.freeze

  def audit_event_icon(event)
    icon = event.action == "auth.sign_in_failed" ? "exclamation-triangle text-danger" : ICONS.fetch(event.action.split(".").first, "dot")
    tag.i(class: "bi bi-#{icon}", aria: { hidden: true })
  end

  # One-line summary, e.g. "Changed tenant status: active → suspended".
  def audit_event_summary(event)
    details = event.details
    extra =
      case event.action
      when "tenant.status_changed" then "#{details["from"]&.humanize} → #{details["to"]&.humanize}"
      when "auth.signed_in" then "with #{details["method"]}" if details["method"]
      when "auth.sign_in_failed" then "wrong #{details["stage"]}" if details["stage"]
      end

    safe_join([ tag.span(event.description, class: "fw-semibold"), event.subject, extra ].compact_blank, " · ")
  end

  # Field changes and changed secret names, as a short list.
  def audit_event_details(event)
    items = event.changes_list.map do |label, (old, new)|
      tag.li { safe_join([ tag.span("#{label}: ", class: "text-body-secondary"), audit_value(old), " → ", audit_value(new) ]) }
    end
    if (secrets = event.details["secrets_changed"]).present?
      items << tag.li { safe_join([ tag.i(class: "bi bi-key me-1", aria: { hidden: true }), "New value for #{secrets.to_sentence}" ]) }
    end
    if (reason = event.details["reason"]).present?
      items << tag.li { safe_join([ tag.span("Reason: ", class: "text-body-secondary"), reason ]) }
    end
    tag.ul(safe_join(items), class: "list-unstyled small mb-0 audit-details") if items.any?
  end

  def audit_filter_path(**changes)
    audit_events_path(params.permit(:category, :tenant, :user).to_h.merge(changes).compact_blank)
  end

  private
    def audit_value(value)
      case value
      when nil, "" then tag.em("blank", class: "text-body-secondary")
      when true then "on"
      when false then "off"
      else tag.span(value.to_s, class: "audit-value")
      end
    end
end
