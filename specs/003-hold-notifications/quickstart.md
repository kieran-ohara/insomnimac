# Quickstart: seeing notifications work

What the acceptance scenarios leave out.

- **The first start**: macOS asks whether insomnimac may send notifications.
  Insomnimac is then listed in System Settings > Notifications.
- **After a rebuild**: check whether macOS asks again. If it does, each
  update's new ad-hoc signature is being treated as a new app (research,
  "Asking permission").
- **Running out without waiting 8 hours**: the tests cover it with a short
  limit; on the Mac mini it is seen only by leaving a hold to run out.
