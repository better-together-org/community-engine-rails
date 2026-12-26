# Let other apps sign people in with your platform

This is off until you turn it on.

1. Open your platform, choose **Edit**, then the **Domains and sign-in** tab.
2. Tick **Let other apps sign people in with this platform** and save.

Apps then use your platform's address as their sign-in provider. If the box cannot be ticked, ask whoever runs your
server to set its encryption keys first.

## Signing keys

**Signing keys**, on the same tab, lists the keys that sign sign-in tokens. They are replaced automatically every
90 days. **Rotate key** replaces the current key now and keeps the old one published for 7 days, so nobody is
interrupted.

If you think a key may have leaked, press **Replace a leaked key** instead. It withdraws every earlier key at once,
so apps reject anything those keys signed and people may have to sign in again. Apps may cache the key list for a few
minutes.

## Who can sign in

Someone signing in to another app needs a confirmed account here with the required agreements accepted. An app tied to
one community admits only its active members; choosing that community on screen comes with the app form. People who are refused see the reason.

Removing a membership or suspending it cancels the access that app was given. To keep someone out of an app that is
open to everyone here, suspend their platform membership.
