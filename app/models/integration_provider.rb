# The third-party services a tenant's store can connect to, and the fields
# each one needs. Settings are shown in the console; secrets are write-only.
class IntegrationProvider
  Field = Data.define(:key, :label, :secret, :required, :placeholder, :format, :format_message) do
    def initialize(key:, label:, secret: false, required: true, placeholder: nil, format: nil, format_message: nil)
      super
    end
  end

  EMAIL = { format: URI::MailTo::EMAIL_REGEXP, format_message: "must be an email address" }.freeze
  PHONE = { format: /\A\+[1-9]\d{6,14}\z/, format_message: "must be a phone number with country code, e.g. +919812345678" }.freeze

  attr_reader :key, :name, :category, :description, :fields

  def initialize(key:, name:, category:, description:, fields:)
    @key, @name, @category, @description, @fields = key, name, category, description, fields.freeze
    freeze
  end

  CATALOG = [
    new(key: "razorpay", name: "Razorpay", category: "Payments",
        description: "Cards, UPI and netbanking checkout.",
        fields: [
          Field.new(key: "key_id", label: "Key ID", placeholder: "rzp_live_…"),
          Field.new(key: "key_secret", label: "Key secret", secret: true),
          Field.new(key: "webhook_secret", label: "Webhook secret", secret: true, required: false)
        ]),
    new(key: "stripe", name: "Stripe", category: "Payments",
        description: "International card payments.",
        fields: [
          Field.new(key: "publishable_key", label: "Publishable key", placeholder: "pk_live_…"),
          Field.new(key: "secret_key", label: "Secret key", secret: true),
          Field.new(key: "webhook_secret", label: "Webhook signing secret", secret: true, required: false)
        ]),
    new(key: "sendgrid", name: "SendGrid", category: "Email",
        description: "Order confirmations and other customer emails.",
        fields: [
          Field.new(key: "from_email", label: "From address", placeholder: "orders@example.com", **EMAIL),
          Field.new(key: "api_key", label: "API key", secret: true)
        ]),
    new(key: "twilio", name: "Twilio", category: "SMS",
        description: "Order and delivery text messages.",
        fields: [
          Field.new(key: "account_sid", label: "Account SID", placeholder: "AC…"),
          Field.new(key: "from_number", label: "From number", placeholder: "+919812345678", **PHONE),
          Field.new(key: "auth_token", label: "Auth token", secret: true)
        ]),
    new(key: "shiprocket", name: "Shiprocket", category: "Shipping",
        description: "Courier booking and shipment tracking.",
        fields: [
          Field.new(key: "api_user_email", label: "API user email", **EMAIL),
          Field.new(key: "api_user_password", label: "API user password", secret: true)
        ])
  ].freeze

  BY_KEY = CATALOG.index_by(&:key).freeze

  def self.all = CATALOG
  def self.keys = BY_KEY.keys
  def self.find(key) = BY_KEY[key.to_s]

  def secret_fields = fields.select(&:secret)
  def setting_fields = fields.reject(&:secret)
end
