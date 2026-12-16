module ApplicationHelper
  # Bootstrap alert variant for a flash key.
  def flash_class(type)
    case type.to_s
    when "notice" then "success"
    when "alert" then "danger"
    else "info"
    end
  end

  # Sidebar entry that highlights itself on its own page (and, unless exact: true, on pages below it).
  def sidebar_link(label, path, icon:, exact: path == root_path)
    active = exact ? current_page?(path) : request.path.start_with?(path)

    link_to path, class: [ "nav-link", { active: active } ], aria: { current: (active ? "page" : nil) } do
      safe_join([ tag.i(class: "bi bi-#{icon}"), tag.span(label) ])
    end
  end
end
