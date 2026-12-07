# Privacy

Back to the [README](../README.md).


- Venus talks only to **YouTube Music** (`music.youtube.com`) and Google's own picture servers for covers (`ytimg.com`, `googleusercontent.com` and similar, over HTTPS). There is **no analytics, no tracking, no ads and no third-party code**, and nothing is sent to the author.
- You sign in on **Google's own sign-in page**, shown inside the app. Venus never reads what you type there: its page scripts only run on `music.youtube.com`, and only read the song title, artist, cover and play position from the player bar. You can check this yourself in [`Venus/Player/PlayerScript.swift`](../Venus/Player/PlayerScript.swift), and a test guards it.
- Your sign-in is kept in the app's private storage on **your** iPad, the same way a browser keeps it. The app also remembers your last recommendations (titles, artists and cover addresses), the last song you played and how far in you were, and downloaded covers there. Deleting the app removes all of it. You can also sign out of YouTube Music from its account menu.
- Because this is an unofficial app that you build yourself, **read the code before you type your Google password into it.** It is short, and it is yours.

