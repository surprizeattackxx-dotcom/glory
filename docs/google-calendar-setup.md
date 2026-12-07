# Google Calendar in GLORY: one-time setup

GLORY signs in to Google with **your own** OAuth client, so nobody else's server is involved and no key is shared.
It asks for one permission only: **read-only access to your calendars**. It never writes anything to Google.
After setup, GLORY shows every calendar that is ticked in Google Calendar's left sidebar: yours, ones shared with you,
subscribed ones, holidays. It's the same set Noctalia showed.

## 1. Create the Google client (about 8 minutes)

1. Open <https://console.cloud.google.com/> and create a **new project** (any name, e.g. `GLORY`).
2. **APIs & Services → Library** → search **Google Calendar API** → **Enable**.
3. **APIs & Services → OAuth consent screen** (also called "Google Auth Platform"):
   - User type: **External**. App name: `GLORY`. Support and developer email: your own.
   - **Publish the app** ("Publishing status: In production"). Do this, or Google makes the sign-in expire every 7 days.
     GLORY is only for you, so Google never reviews it. You will see a "Google hasn't verified this app" warning once when you
     approve. Click **Advanced → Go to GLORY (unsafe)**. That is expected for your own app.
4. **APIs & Services → Credentials → Create credentials → OAuth client ID** → application type **Desktop app** → Create.
5. Copy the **Client ID** and the **Client secret**.

## 2. Connect in GLORY

Settings → **Calendar & Weather** → Source: **Google account**.

1. Paste the Client ID, press **Enter**. Paste the Client secret, press **Enter**. (Both are stored in `~/.config/glory/google-client.json`, mode 600, and are never shown again.)
2. Press **Connect**. Your browser opens Google's approval page. Approve. The tab says GLORY is connected.
3. The calendars appear in the list below, each with a colour dot and an on/off switch. Untick a calendar in Google Calendar to remove it from GLORY too.

## Notes

- The refresh token lives in `~/.config/glory/google-token.json` (mode 600). **Disconnect** deletes it. You can also revoke GLORY any time at <https://myaccount.google.com/permissions>.
- If the sign-in ever expires, the settings row says so; press **Reconnect**.
- Until Google is connected, any iCal links you added keep working.
- Never paste the Client secret anywhere except GLORY's field.
- Command line: `qs -c glory ipc call gcal state` shows connected / not connected (no secrets).
