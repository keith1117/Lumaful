# Lumaful

Lumaful helps students find campus events, save plans and meet people who share their interests. Hosts can publish an event, manage RSVPs and waitlists, check in attendees and send updates.

A student team built Lumaful. The [project history](https://github.com/keith1117/Lumaful/commits/project-history/) preserves the dates and merge relationships of all 548 commits.

For privacy, teammates appear under aliases. We removed course submissions, screenshots and private configuration from the public history. This changed the commit hashes and left some records without a visible diff.

## Selected contributions by [@keith1117](https://github.com/keith1117/Lumaful/commits/project-history/?author=keith1117)

| Feature | What changed |
| --- | --- |
| User dashboard | [Show upcoming RSVPs](https://github.com/keith1117/Lumaful/commit/e2c945e9158b54dbd1f9a1ef08dce6a631017c82) and [link members to each event’s RSVP form](https://github.com/keith1117/Lumaful/commit/240e957c34cef1408ce302540cf044ec7731d117) from the dashboard. |
| Event activity | [Let signed-in participants comment on events](https://github.com/keith1117/Lumaful/commit/00e9c51c23ca1abe1bb78de30e2947a8b057f0cb) and [queue message previews for eligible attendees](https://github.com/keith1117/Lumaful/commit/ff346b3d8ac139537d6871e08ec566d681539e6a). |
| Featured events | [Add a database flag and Cucumber acceptance scenarios](https://github.com/keith1117/Lumaful/commit/eb35e5e22d560e1df63c870d75e89302794cd658) for featuring events. |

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
