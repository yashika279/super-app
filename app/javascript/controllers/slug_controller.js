import { Controller } from "@hotwired/stimulus"

// Suggests a tenant slug from its name until the slug is edited by hand.
export default class extends Controller {
  static targets = ["name", "slug"]

  connect() {
    this.edited = this.slugTarget.value !== ""
  }

  nameChanged() {
    if (this.edited) return
    this.slugTarget.value = this.nameTarget.value
      .toLowerCase()
      .normalize("NFKD").replace(/[̀-ͯ]/g, "")
      .replace(/[^a-z0-9]+/g, "-")
      .replace(/^-+|-+$/g, "")
      .slice(0, 40)
      .replace(/-+$/, "")
  }

  slugEdited() {
    this.edited = this.slugTarget.value !== ""
  }
}
