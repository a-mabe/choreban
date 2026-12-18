# Choreban

A shared kanban board that a group of roommates uses to divide up and track household chores.

## Language

**Household**:
The group of people who live together and share one set of chores. Each Member belongs to exactly one Household.
_Avoid_: Home, house, team, group, family

**Member**:
A person who belongs to a Household. All Members are equals; none has authority over another.
_Avoid_: User, roommate, flatmate, participant

**Former Member**:
A person who has left the Household. They can no longer be made an Assignee, but their name stays on the Chores they were assigned in Done and in the History.
_Avoid_: Deleted member, inactive member, ex-member

**Chore**:
A single, one-off piece of household work that moves across the Board until it is done. Chores do not recur.
_Avoid_: Task, card, ticket, job, item

**Assignee**:
The one Member a Chore belongs to, if any. A Chore has either no Assignee or exactly one.
_Avoid_: Owner, doer, responsible

**Board**:
The kanban view of a Household's Chores, arranged in three fixed columns: To do, Doing and Done.
_Avoid_: Kanban, list, dashboard

**History**:
Where a Chore goes once it has been in Done for 7 days without moving out. It leaves the Board, but it can still be looked up or put back in To do.
_Avoid_: Archive, log, completed list

**Due date**:
The day a Chore should be finished by. It is a day only, with no time.
_Avoid_: Deadline, due time

**Overdue**:
Describes a Chore in To do or Doing whose Due date has passed.
_Avoid_: Late, expired
