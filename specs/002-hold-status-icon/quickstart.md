# Quickstart: seeing the icon work

What the acceptance scenarios leave out.

- **After installing the new build**: the running agent keeps the old binary
  until it is restarted (`docs/setup.md`, "To update it").
- **App Nap**: with the Mac idle for several minutes and no window open,
  a hold from the iPad should still turn the icon on within 2 seconds. A
  slower change means App Nap is delaying the process despite its declared
  activity (research, "App Nap").
- **Expiry without waiting 8 hours**: the tests cover it with a short limit;
  on the Mac mini it is seen only by leaving a hold to run out.
