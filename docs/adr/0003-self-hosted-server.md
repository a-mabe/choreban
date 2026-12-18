# A self-hosted server instead of a backend service

Choreban runs its own Go server with a SQLite database on a machine at home, instead of using a hosted backend service such as Supabase or Firebase. The reason is to avoid depending on a third-party service: the Household's data and the app's availability stay under the Household's own control. We gave up the sign-in, database hosting and live updates those services provide.
