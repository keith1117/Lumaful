# Lumaful

Lumaful helps students find campus events, save plans and meet people who share their interests. Hosts can publish an event, manage RSVPs and waitlists, check in attendees and send updates.

This repository contains a public snapshot of a collaborative software engineering project. The application and test suites were built by the project team. The original Git history, course submissions, team identifiers and deployment credentials are excluded for privacy.

## Run locally

Use Ruby 3.4.13, Bundler and PostgreSQL. Start PostgreSQL and make sure your local role can create the development and test databases.

```sh
bundle install
bin/rails db:prepare
bin/dev
```

Open [localhost:3000](http://localhost:3000). The default development database is `lumaful_development`. Set `PGHOST`, `PGUSER` and `PGPASSWORD` in your shell if PostgreSQL requires them.

## Tests

The project uses RSpec for application tests and Cucumber for user scenarios. School verification tests use fictional schools under the reserved .test domain. Test mail stays in memory.

```sh
RAILS_ENV=test bin/rails db:prepare
bundle exec rspec
bundle exec cucumber
```

## External services

Live billing and SMS delivery require separate Stripe and Twilio accounts. Use your own service credentials through environment variables. Keep local keys and database exports out of version control.
