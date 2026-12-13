# Cookies are Secure in production (Heroku terminates TLS and forwards X-Forwarded-Proto, so Rails sees https).
# SESSION_COOKIE_SECURE=false turns it off for a plain-http staging or local container.
secure = ENV.fetch('SESSION_COOKIE_SECURE', Rails.env.production?.to_s) == 'true'

Rails.application.config.session_store :cookie_store,
  key: '_dna_admin_session',
  secure: secure,
  same_site: :lax
