# German Uni Finder: Flutter frontend

This is a rough Flutter web frontend for the FastAPI backend in `C:\German_uni`. The backend's API is described in `openapi.json` and `FRONTEND_CONTEXT.md` in that folder.

## Run

1. Start the backend:

   ```
   cd C:\German_uni
   venv\Scripts\python main.py
   ```

2. Start the frontend on port 5173. Google sign-in redirects to `http://localhost:5173/auth/callback`, and the backend's CORS settings allow that origin by default.

   ```
   cd C:\German_uni_frontend
   C:\Users\Admin\flutter\bin\flutter run -d chrome --web-port 5173
   ```

   If the backend runs somewhere else, add `--dart-define=API_BASE=http://host:port`.

## Layout

| File | What it does |
|---|---|
| `lib/api/api.dart` | HTTP client and session. Stores tokens, adds the bearer header, refreshes after a 401 and turns errors into readable messages. |
| `lib/util.dart` | Formatting helpers. Parses decimals sent as strings, shows "not stated" for null values, marks approximate values, formats intake labels and caches filter options. |
| `lib/widgets/common.dart` | Shared widgets: loader, pager, filter chips, dropdowns and the program card. |
| `lib/screens/` | Screens: programs, program detail, cost estimate, universities, deadlines, quick check, eligibility, profiles, shortlist, notifications, auth callback. |

The screens read responses as JSON maps. They don't use generated models.
