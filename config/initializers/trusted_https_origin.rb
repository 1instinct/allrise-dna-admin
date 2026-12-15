# Behind Heroku's router the app sees plain HTTP, so request.base_url is "http://host"
# while the browser sends Origin: "https://host". Rails' CSRF origin check then rejects
# every form post. Keep the check on and accept only the https twin of this same host.
module TrustedHttpsOrigin
  private

  def valid_request_origin?
    return true if super

    request.origin.present? && request.origin == request.base_url.sub(%r{\Ahttp://}, 'https://')
  end
end

ActionController::Base.prepend(TrustedHttpsOrigin) if Rails.env.production?
