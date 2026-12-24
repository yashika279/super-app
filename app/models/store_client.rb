require "net/http"

# Talks to the store app's internal API.
class StoreClient
  class Error < StandardError; end

  # Creating a database and loading the schema takes a few seconds; the store
  # itself gives up after 120.
  TIMEOUT = 150

  # Sends the request; returns [status code, parsed JSON body]. Replaced in tests.
  class_attribute :transport, default: ->(url, token) {
    uri = URI(url)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 5, read_timeout: TIMEOUT) do |http|
      http.post(uri.request_uri, "", "Authorization" => "Bearer #{token}", "Accept" => "application/json")
    end
    [ response.code.to_i, (JSON.parse(response.body) if response.body.present?) ]
  }

  # Asks the store to create the tenant's database and owner account.
  # Returns the steps it took, e.g. { "database" => "created", "owner" => "created" }.
  def self.provision(tenant)
    config = Rails.configuration.x.store
    raise Error, "STORE_PROVISIONING_TOKEN is not set" if config.provisioning_token.blank?

    status, body = transport.call("#{config.url.chomp("/")}/internal/tenants/#{ERB::Util.url_encode(tenant.slug)}/provision", config.provisioning_token)
    return body.fetch("steps") if status == 200

    message = body.is_a?(Hash) && body["error"].presence
    raise Error, message || "store answered #{status}"
  rescue SystemCallError, IOError, Timeout::Error, SocketError, OpenSSL::SSL::SSLError, JSON::ParserError => error
    raise Error, "couldn't reach the store app (#{error.class}: #{error.message})"
  end
end
