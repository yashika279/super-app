# Machine-to-machine API (the store app). Bearer tokens from ApiClient; no
# cookies or sessions. Responses can contain secrets, so nothing is cached by
# intermediaries and production forces HTTPS.
module Api
  class BaseController < ActionController::API
    include ActionController::HttpAuthentication::Token::ControllerMethods

    before_action :authenticate_client
    after_action :no_shared_caching

    rate_limit to: 600, within: 1.minute, by: -> { request.remote_ip },
               with: -> { render_error :too_many_requests, "Too many requests" }

    rescue_from ActiveRecord::RecordNotFound do
      render_error :not_found, "Not found"
    end

    private
      attr_reader :current_client

      def authenticate_client
        @current_client = authenticate_with_http_token { |token, _options| ApiClient.authenticate(token) }
        return current_client.record_use!(request.remote_ip) if current_client

        response.headers["WWW-Authenticate"] = %(Bearer realm="platform")
        render_error :unauthorized, "Missing or invalid API token"
      end

      def render_error(status, message)
        render json: { error: message }, status: status
      end

      # The store may keep its own copy and revalidate with If-None-Match, but
      # proxies and browsers must never store a response.
      def no_shared_caching
        response.headers["Cache-Control"] = "private, no-store"
      end
  end
end
