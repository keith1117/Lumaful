# README

This README would normally document whatever steps are necessary to get the
application up and running.

Things you may want to cover:

* Ruby version

* System dependencies

* Configuration

* Database creation

* Database initialization

* How to run the test suite

* Services (job queues, cache servers, search engines, etc.)

* Deployment instructions

* ...

## Production email and SMS

Set `APP_HOST` to the public hostname and `MAIL_FROM` to the verified sender address. Production email links use HTTPS.

For an external SMTP server, set `SMTP_ADDRESS` and, if needed, `SMTP_PORT` (defaults to 587). The connection uses STARTTLS. Set `SMTP_USERNAME` and `SMTP_PASSWORD` if the server requires authentication.

For SMS, set `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, and `TWILIO_FROM_NUMBER`. Set `TWILIO_STATUS_CALLBACK_URL` to the public HTTPS URL for `/webhooks/twilio/status`. The app adds a delivery token to the callback URL. Preserve the public host, scheme, and query string when forwarding the callback to Rails.
