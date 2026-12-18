# One server per Household

Each running Choreban server holds exactly one Household, and the data has no Household record: the whole server belongs to it. A second home runs its own server, and the app is set to whichever server address it should use. We chose this over supporting many Households on one server because Choreban is a personal project for a single home. Dropping multiple Households removes invites, per-Household access rules and keeping Households' data apart.

## Consequences

Supporting more than one Household on a server later would mean adding a Household to every Chore and Member, and moving existing data over.
