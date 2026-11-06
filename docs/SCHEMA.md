# Schema reference

The schema that Schema Studio renders: its **meta-model** (the kinds of thing a schema is made of) and the **seed content** derived from the "Data Model Overview" reference screenshot.

Source of truth: `lib/schema/models.dart` (meta-model) and `lib/schema/schema_data.dart` (seed content). This document is a readable copy; if they disagree, the code wins.

## Meta-model

| Concept | Meaning | Fields |
|---|---|---|
| **Domain** | A titled panel grouping related entities (e.g. Budgeting). May be *nested* (a lightweight outline inside another panel, e.g. Portfolio). | `id`, `title`, `rect` (x, y, w, h), `nested` |
| **Entity** | A box representing one entity of the installation. | `id` (unique), `label`, `domain` (a Domain id), `x` (left), `cy` (vertical centre), `color`, `style`, optional fixed `width` |
| **Relationship** | A line between two entities. Direction is parent (`from`) to child (`to`). | `from`, `to` (Entity ids), `kind`, `dx` (elbow trunk offset) |
| **Timebox** | A rotated, bracketed label for nested time intervals (Work and Plans panel only). | `label`, `lineX`, `top`, `bottom`, `textY`, `color` |

**Entity styles:** `box` (standard), `small` (version / key-result entities), `pill` (actor with person icon), `outline` (Work Item), `flag` (Milestone).

**Relationship kinds:** `elbow` (tree: down the parent's left edge, then into the child), `straight` (right edge to left edge), `vertical` (bottom to top), `curve` (S-curve, right edge to left edge).

Coordinates are in the reference image's pixel space, 1260 x 742. Lines are routed from entity rectangles, so they follow a box if it moves. Relationships carry no cardinality or label in v1.

## Seed content

16 domains (plus 1 nested group), 88 entities, 65 relationships, 3 timeboxes.

### Budgeting

`id: budgeting`

| Entity | id | Style |
|---|---|---|
| Period | `period` | box |
| Budget | `budget` | box |
| Year | `year` | box |
| Annual Budget | `annual_budget` | box |
| Quarter | `quarter` | box |
| Quarterly Budget | `quarterly_budget` | box |
| Month | `month` | box |
| Monthly Budget | `monthly_budget` | box |
| Week | `week` | box |
| Day | `day` | box |
| Rate | `rate` | box |
| Cost | `cost` | box |
| Expense | `expense` | box |

Relationships (parent → child, kind):

- Period → Year, elbow
- Year → Quarter, elbow
- Quarter → Month, elbow
- Month → Week, elbow
- Week → Day, elbow
- Budget → Annual Budget, elbow
- Annual Budget → Quarterly Budget, elbow
- Quarterly Budget → Monthly Budget, elbow
- Year → Annual Budget, straight
- Quarter → Quarterly Budget, straight
- Month → Monthly Budget, straight
- Annual Budget → Rate, curve
- Annual Budget → Cost, curve
- Annual Budget → Expense, curve
- Quarterly Budget → Cost, curve
- Quarterly Budget → Expense, curve
- Monthly Budget → Cost, curve
- Monthly Budget → Expense, curve

### People

`id: people`

| Entity | id | Style |
|---|---|---|
| Value Stream | `value_stream` | box |
| Solution Train | `solution_train` | pill |
| Agile Release Train | `agile_release_train` | pill |
| Team | `team` | pill |
| User | `user` | pill |
| Job Family | `job_family` | box |
| Job Profile | `job_profile` | box |
| Location | `location` | box |
| Skill | `skill` | box |
| Expertise | `expertise` | box |
| Cost Per Point | `cost_per_point` | box |
| Involvement | `involvement` | box |

Relationships (parent → child, kind):

- Value Stream → Solution Train, elbow
- Value Stream → Agile Release Train, elbow
- Solution Train → Agile Release Train, elbow
- Agile Release Train → Team, vertical
- Team → User, vertical
- Agile Release Train → Cost Per Point, curve
- Team → Cost Per Point, straight

### Goal Management

`id: goals`

| Entity | id | Style |
|---|---|---|
| Solution PI Objective | `solution_pi_objective` | box |
| Program PI Objective | `program_pi_objective` | box |
| Team PI Objective | `team_pi_objective` | box |
| Iteration Goal | `iteration_goal` | box |

Relationships (parent → child, kind):

- Solution PI Objective → Program PI Objective, elbow
- Program PI Objective → Team PI Objective, elbow

### Objectives & Key Results

`id: okr`

| Entity | id | Style |
|---|---|---|
| Ultimate Objective | `ultimate_objective` | box |
| Objective | `objective` | box |
| Key Result | `kr_ultimate` | small |
| Indicator | `indicator` | small |
| Key Result | `kr_indicator` | small |
| Strategic Objective | `strategic_objective` | box |
| Key Result | `kr_strategic` | small |
| Tactical Objective | `tactical_objective` | box |
| Key Result | `kr_tactical` | small |

Relationships (parent → child, kind):

- Ultimate Objective → Strategic Objective, elbow
- Strategic Objective → Tactical Objective, elbow
- Ultimate Objective → Key Result, elbow
- Key Result → Indicator, straight
- Indicator → Key Result, straight
- Objective → Key Result, elbow
- Strategic Objective → Key Result, elbow
- Tactical Objective → Key Result, elbow

### Retrospectives

`id: retro`

| Entity | id | Style |
|---|---|---|
| Retrospective | `retrospective` | box |
| Feedback | `feedback` | box |
| Vote | `vote` | box |
| Action Item | `action_item` | box |

Relationships (parent → child, kind):

- Retrospective → Feedback, elbow
- Retrospective → Action Item, elbow
- Feedback → Vote, straight

### Capacity Planning

`id: capacity`

| Entity | id | Style |
|---|---|---|
| Headcount | `headcount` | box |
| Work Allocation | `work_allocation` | box |
| Availability | `availability` | box |
| Demand | `demand` | box |

Relationships (parent → child, kind):

- Work Allocation → Demand, elbow
- Work Allocation → Availability, straight

### Test Management

`id: test`

| Entity | id | Style |
|---|---|---|
| Test Plan | `test_plan` | box |
| Test Plan Run | `test_plan_run` | box |
| Test Case | `test_case` | box |
| Test Case Run | `test_case_run` | box |
| Test Step | `test_step` | box |
| Test Step Run | `test_step_run` | box |

Relationships (parent → child, kind):

- Test Plan → Test Plan Run, straight
- Test Case → Test Case Run, straight
- Test Step → Test Step Run, straight
- Test Plan → Test Case, vertical
- Test Case → Test Step, vertical
- Test Plan Run → Test Case Run, vertical
- Test Case Run → Test Step Run, vertical

### Work and Plans

`id: work`

| Entity | id | Style |
|---|---|---|
| Milestone | `milestone` | flag |
| Portfolio Epic | `portfolio_epic` | box |
| Epic | `epic` | box |
| Feature | `feature` | box |
| User Story | `user_story` | box |
| Task | `task` | box |
| Bug | `bug` | box |
| Work Item | `work_item` | outline |
| Key Milestone | `key_milestone` | box |
| Definition of Done | `definition_of_done` | box |
| Acceptance Criteria | `acceptance_criteria` | box |
| Measurement | `measurement` | box |
| Personal Task | `personal_task` | box |
| Requirement | `requirement` | box |

Relationships (parent → child, kind):

- Portfolio Epic → Epic, elbow
- Epic → Feature, elbow
- Feature → User Story, elbow
- Feature → Bug, elbow
- User Story → Task, elbow
- Work Item → Key Milestone, elbow
- Work Item → Definition of Done, elbow
- Work Item → Acceptance Criteria, elbow
- Work Item → Measurement, elbow
- Work Item → Personal Task, elbow
- Work Item → Requirement, elbow

### Product Management

`id: product`

| Entity | id | Style |
|---|---|---|
| Solution | `solution` | box |
| Solution Version | `solution_version` | small |
| Product | `product` | box |
| Product Version | `product_version` | small |
| Component | `component` | box |
| Component Version | `component_version` | small |

Relationships (parent → child, kind):

- Solution → Solution Version, elbow
- Solution → Product, elbow
- Product → Product Version, elbow
- Product → Component, elbow
- Component → Component Version, elbow

### Risk Management

`id: risk`

| Entity | id | Style |
|---|---|---|
| Risk | `risk` | box |
| Risk Action | `risk_action` | box |

Relationships (parent → child, kind):

- Risk → Risk Action, elbow

### Time Tracking

`id: time`

| Entity | id | Style |
|---|---|---|
| Timesheet | `timesheet` | box |
| Time Record | `time_record` | box |
| Time | `time` | box |

### Incident Management

`id: incident`

| Entity | id | Style |
|---|---|---|
| Incident | `incident` | box |

### Release Management

`id: release`

| Entity | id | Style |
|---|---|---|
| Package | `package` | box |
| Build | `build` | box |

Relationships (parent → child, kind):

- Package → Build, elbow

### Dependency Management

`id: dependency`

| Entity | id | Style |
|---|---|---|
| Impediment | `impediment` | box |
| Dependency | `dependency` | box |

### Vacation

`id: vacation`

| Entity | id | Style |
|---|---|---|
| Public Holiday | `public_holiday` | box |
| Sick Day | `sick_day` | box |
| Vacation | `vacation` | box |
| Day On | `day_on` | box |

### Request Management

`id: request`

| Entity | id | Style |
|---|---|---|
| Requester | `requester` | pill |
| Request (or Idea) | `request` | box |

### Portfolio (nested group)

`id: portfolio`, inside Work and Plans

| Entity | id | Style |
|---|---|---|

### Time-boxes (Work and Plans)

Outermost to innermost: Solution Planning Interval ⊃ Release (or Planning Interval) ⊃ Team Iteration.

## Planned JSON persistence format (not implemented)

Open/save is deferred. The intended file is a direct serialisation of the meta-model:

```json
{
  "canvas": { "width": 1260, "height": 742 },
  "domains": [ { "id": "budgeting", "title": "Budgeting", "rect": [49, 92, 315, 235], "nested": false } ],
  "entities": [ { "id": "year", "label": "Year", "domain": "budgeting", "x": 58, "cy": 172, "color": "#1F2933", "style": "box" } ],
  "relationships": [ { "from": "year", "to": "quarter", "kind": "elbow", "dx": 6 } ],
  "timeboxes": [ { "label": "Team Iteration", "lineX": 118, "top": 556, "bottom": 654, "textY": 605, "color": "#1E6FD0" } ]
}
```

## Known uncertainties (from reading the screenshot)

- Connector routing is a best reading: Annual/Quarterly/Monthly Budget to Rate/Cost/Expense, Agile Release Train to Cost Per Point, the Test Management run/step lines.
- Headcount (Capacity Planning) has no relationship; the image was unclear.
- Budgeting, People and Test Management lines may include or omit links that the original draws; confirm against your installation's real model.
- Faint or small labels ("Availability", "Day On", "Job Profile", "Component Version") were transcribed as best as possible.
