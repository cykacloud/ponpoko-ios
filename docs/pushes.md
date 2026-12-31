# Pushes of your own GitLab

By itself Ponpoko asks for news whenever iOS wakes it. From 19.3 on GitLab can also send pushes, straight from your server to
Apple, with nobody in between. Apple lets a server push only to apps signed by the same team, so this is for those who sign
the app with a paid Apple account and run their own GitLab, or know somebody who does.

**It hasn't been tried on a live server yet.** The app's side is covered by tests, and the way it asks is written from
GitLab's own code and documentation. If you try it, tell us in the issues how it went.

## What travels

The app asks for pushes that carry two numbers, the to-do's and yours. No title, no name and no address of your server goes
through Apple. On the device a small extension asks your GitLab what the to-do is, with the same token as the app, and shows it in
your language. If the server can't be reached at that moment, the notification says only that there is something new.

The app goes on asking by itself as well, and tells of each to-do once.

## On the server

In Apple's developer account make a key with the Apple Push Notifications service, and put the `.p8` file on the server. In
`/etc/gitlab/gitlab.rb`:

```ruby
gitlab_rails['mobile_push_apns_auth_key_path'] = "/etc/gitlab/mobile_push_apns_auth_key.p8"
gitlab_rails['mobile_push_apns_key_id'] = "ABCDE12345"
gitlab_rails['mobile_push_apns_team_id'] = "ABCDE12345"
gitlab_rails['mobile_push_apns_topic'] = "cloud.cyka.ponpoko" # or the identifier you sign with
```

Run `gitlab-ctl reconfigure`. GitLab keeps the rest behind flags, which are switched on in `gitlab-rails console`:

```ruby
Feature.enable(:mobile_push_registration_api)
Feature.enable(:mobile_push_notifications_dispatch)
Feature.enable(:mobile_push_notifications) # only before 19.6
```

What GitLab says of them is in its [documentation](https://docs.gitlab.com/api/mobile_push_subscriptions/), which changes from version to version.

## In the app

The unsigned `.ipa` has no part for this: with a free account it would cost one more of the few names Apple gives out a week.
Build the app with it:

```bash
PUSH=YES xcodegen generate && open Ponpoko.xcodeproj
```

Choose your team for all four targets and run it. Turn on Settings → Notifications: when the server takes the device, it is named
there under "Pushes from the server".
