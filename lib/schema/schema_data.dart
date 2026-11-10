import 'dart:ui';

import 'models.dart';

// Palette sampled by eye from the reference "Data Model Overview" image.
const _ink = Color(0xFF2B2B33);
const _gray = Color(0xFF8A8A93);
const _green = Color(0xFF2E7D32);
const _purple = Color(0xFF5B1FA6);
const _lilac = Color(0xFFAD6EE0);
const _teal = Color(0xFF1E9E8A);
const _blue = Color(0xFF1E6FD0);
const _indigo = Color(0xFF2F3E9E);
const _red = Color(0xFFD0312D);
const _orange = Color(0xFFF0802B);
const _brown = Color(0xFF8A3A10);
const _pink = Color(0xFFE0197D);
const _cyan = Color(0xFF18B3D6);
const _salmon = Color(0xFFF4856E);
const _olive = Color(0xFFA3A81A);
const _amber = Color(0xFFE8A317);
const _skyBlue = Color(0xFF8EC5F0);
const _peach = Color(0xFFF5B36B);

Entity _e(
  String id,
  String label,
  String domain,
  double x,
  double cy,
  Color color, {
  EntityStyle style = EntityStyle.box,
  double? width,
}) => Entity(
  id: id,
  label: label,
  domain: domain,
  x: x,
  cy: cy,
  color: color,
  style: style,
  width: width,
);

Entity _s(
  String id,
  String label,
  String domain,
  double x,
  double cy,
  Color color,
) => _e(id, label, domain, x, cy, color, style: EntityStyle.small);

Entity _p(String id, String label, String domain, double x, double cy) =>
    _e(id, label, domain, x, cy, _gray, style: EntityStyle.pill);

/// The schema derived from the reference image, laid out one-to-one with it.
/// Coordinates are in the reference image's pixel space (~1260 x 742).
const _canvas = Size(1260, 742);

final SchemaModel referenceSchema = SchemaModel(
  canvasSize: _canvas,
  domains: const [
    Domain('budgeting', 'Budgeting', Rect.fromLTWH(49, 92, 315, 235)),
    Domain('people', 'People', Rect.fromLTWH(373, 92, 376, 235)),
    Domain('goals', 'Goal Management', Rect.fromLTWH(757, 92, 173, 173)),
    Domain('okr', 'Objectives & Key Results', Rect.fromLTWH(938, 92, 295, 224)),
    Domain('retro', 'Retrospectives', Rect.fromLTWH(757, 273, 173, 125)),
    Domain('capacity', 'Capacity Planning', Rect.fromLTWH(757, 406, 173, 141)),
    Domain('test', 'Test Management', Rect.fromLTWH(938, 324, 295, 173)),
    Domain('work', 'Work and Plans', Rect.fromLTWH(49, 335, 476, 396)),
    Domain('product', 'Product Management', Rect.fromLTWH(535, 335, 214, 200)),
    Domain('risk', 'Risk Management', Rect.fromLTWH(535, 543, 110, 94)),
    Domain('time', 'Time Tracking', Rect.fromLTWH(654, 543, 95, 188)),
    Domain('incident', 'Incident Management', Rect.fromLTWH(535, 645, 110, 86)),
    Domain('release', 'Release Management', Rect.fromLTWH(757, 555, 173, 100)),
    Domain(
      'dependency',
      'Dependency Management',
      Rect.fromLTWH(757, 664, 173, 67),
    ),
    Domain('vacation', 'Vacation', Rect.fromLTWH(938, 505, 195, 115)),
    Domain('request', 'Request Management', Rect.fromLTWH(938, 628, 195, 103)),
    Domain(
      'portfolio',
      'Portfolio',
      Rect.fromLTWH(162, 418, 204, 238),
      nested: true,
    ),
  ],
  entities: [
    // Budgeting
    _e('period', 'Period', 'budgeting', 58, 140, _ink),
    _e('budget', 'Budget', 'budgeting', 127, 140, _ink),
    _e('year', 'Year', 'budgeting', 58, 172, _ink),
    _e('annual_budget', 'Annual Budget', 'budgeting', 127, 172, _ink),
    _e('quarter', 'Quarter', 'budgeting', 68, 204, _ink),
    _e('quarterly_budget', 'Quarterly Budget', 'budgeting', 137, 204, _ink),
    _e('month', 'Month', 'budgeting', 78, 236, _ink),
    _e('monthly_budget', 'Monthly Budget', 'budgeting', 151, 236, _ink),
    _e('week', 'Week', 'budgeting', 88, 270, _ink),
    _e('day', 'Day', 'budgeting', 96, 303, _ink),
    _e('rate', 'Rate', 'budgeting', 303, 172, _green),
    _e('cost', 'Cost', 'budgeting', 303, 204, _purple),
    _e('expense', 'Expense', 'budgeting', 303, 236, _brown),

    // People
    _e('value_stream', 'Value Stream', 'people', 425, 135, _teal),
    _p('solution_train', 'Solution Train', 'people', 478, 169),
    _p('agile_release_train', 'Agile Release Train', 'people', 468, 203),
    _p('team', 'Team', 'people', 556, 241),
    _p('user', 'User', 'people', 556, 271),
    _e('job_family', 'Job Family', 'people', 456, 241, _purple),
    _e('job_profile', 'Job Profile', 'people', 456, 269, _lilac),
    _e('location', 'Location', 'people', 387, 269, _orange),
    _e('skill', 'Skill', 'people', 456, 298, _ink),
    _e('expertise', 'Expertise', 'people', 498, 298, _ink),
    _e('cost_per_point', 'Cost Per Point', 'people', 652, 241, _gray),
    _e('involvement', 'Involvement', 'people', 652, 271, _cyan),

    // Goal Management
    _e(
      'solution_pi_objective',
      'Solution PI Objective',
      'goals',
      772,
      135,
      _indigo,
    ),
    _e(
      'program_pi_objective',
      'Program PI Objective',
      'goals',
      791,
      172,
      _blue,
    ),
    _e('team_pi_objective', 'Team PI Objective', 'goals', 810, 208, _teal),
    _e('iteration_goal', 'Iteration Goal', 'goals', 772, 243, _teal),

    // Objectives & Key Results
    _e('ultimate_objective', 'Ultimate Objective', 'okr', 952, 156, _purple),
    _e('objective', 'Objective', 'okr', 1139, 156, _purple),
    _s('kr_ultimate', 'Key Result', 'okr', 1004, 178, _pink),
    _s('indicator', 'Indicator', 'okr', 1087, 178, _brown),
    _s('kr_indicator', 'Key Result', 'okr', 1172, 178, _pink),
    _e('strategic_objective', 'Strategic Objective', 'okr', 976, 207, _purple),
    _s('kr_strategic', 'Key Result', 'okr', 1032, 229, _pink),
    _e('tactical_objective', 'Tactical Objective', 'okr', 1002, 258, _purple),
    _s('kr_tactical', 'Key Result', 'okr', 1046, 280, _pink),

    // Retrospectives
    _e('retrospective', 'Retrospective', 'retro', 772, 316, _green),
    _e('feedback', 'Feedback', 'retro', 797, 345, _green),
    _e('vote', 'Vote', 'retro', 877, 345, _green),
    _e('action_item', 'Action Item', 'retro', 797, 375, _green),

    // Capacity Planning
    _e('headcount', 'Headcount', 'capacity', 772, 452, _gray),
    _e('work_allocation', 'Work Allocation', 'capacity', 772, 485, _olive),
    _e('availability', 'Availability', 'capacity', 872, 485, _skyBlue),
    _e('demand', 'Demand', 'capacity', 788, 523, _ink),

    // Test Management
    _e('test_plan', 'Test Plan', 'test', 1001, 382, _amber),
    _e('test_plan_run', 'Test Plan Run', 'test', 1071, 382, _brown),
    _e('test_case', 'Test Case', 'test', 1006, 419, _orange),
    _e('test_case_run', 'Test Case Run', 'test', 1080, 419, _peach),
    _e('test_step', 'Test Step', 'test', 1028, 456, _olive),
    _e('test_step_run', 'Test Step Run', 'test', 1098, 456, _olive),

    // Vacation
    _e('public_holiday', 'Public Holiday', 'vacation', 962, 556, _teal),
    _e('sick_day', 'Sick Day', 'vacation', 1055, 556, _orange),
    _e('vacation', 'Vacation', 'vacation', 962, 588, _green),
    _e('day_on', 'Day On', 'vacation', 1055, 588, _gray),

    // Release Management
    _e('package', 'Package', 'release', 790, 597, _teal),
    _e('build', 'Build', 'release', 826, 627, _green),

    // Dependency Management
    _e('impediment', 'Impediment', 'dependency', 769, 708, _red),
    _e('dependency', 'Dependency', 'dependency', 849, 708, _red),

    // Request Management
    _p('requester', 'Requester', 'request', 990, 674),
    _e('request', 'Request (or Idea)', 'request', 981, 706, _ink),

    // Risk / Incident / Time Tracking
    _e('risk', 'Risk', 'risk', 546, 585, _salmon),
    _e('risk_action', 'Risk Action', 'risk', 566, 612, _red),
    _e('incident', 'Incident', 'incident', 555, 700, _red),
    _e('timesheet', 'Timesheet', 'time', 664, 595, _ink),
    _e('time_record', 'Time Record', 'time', 664, 650, _ink),
    _e('time', 'Time', 'time', 664, 705, _ink),

    // Product Management
    _e('solution', 'Solution', 'product', 562, 391, _indigo),
    _s('solution_version', 'Solution Version', 'product', 599, 412, _blue),
    _e('product', 'Product', 'product', 574, 438, _blue),
    _s('product_version', 'Product Version', 'product', 624, 459, _teal),
    _e('component', 'Component', 'product', 610, 484, _gray),
    _s('component_version', 'Component Version', 'product', 651, 506, _teal),

    // Work and Plans
    _e(
      'milestone',
      'Milestone',
      'work',
      66,
      445,
      _ink,
      style: EntityStyle.flag,
      width: 68,
    ),
    _e('portfolio_epic', 'Portfolio Epic', 'work', 172, 462, _purple),
    _e('epic', 'Epic', 'work', 214, 505, _teal),
    _e('feature', 'Feature', 'work', 250, 535, _green),
    _e('user_story', 'User Story', 'work', 290, 566, _blue),
    _e('task', 'Task', 'work', 326, 596, _indigo),
    _e('bug', 'Bug', 'work', 290, 626, _red),
    _e(
      'work_item',
      'Work Item',
      'work',
      387,
      440,
      _ink,
      style: EntityStyle.outline,
    ),
    _e('key_milestone', 'Key Milestone', 'work', 410, 472, _red),
    _e('definition_of_done', 'Definition of Done', 'work', 410, 499, _green),
    _e('acceptance_criteria', 'Acceptance Criteria', 'work', 410, 527, _orange),
    _e('measurement', 'Measurement', 'work', 410, 554, _orange),
    _e('personal_task', 'Personal Task', 'work', 410, 582, _teal),
    _e('requirement', 'Requirement', 'work', 410, 610, _orange),
  ],
  relationships: const [
    // Budgeting: time hierarchy (staircase)
    Relationship('period', 'year', LinkKind.elbow, dx: 6),
    Relationship('year', 'quarter', LinkKind.elbow, dx: 6),
    Relationship('quarter', 'month', LinkKind.elbow, dx: 6),
    Relationship('month', 'week', LinkKind.elbow, dx: 6),
    Relationship('week', 'day', LinkKind.elbow, dx: 6),
    // Budgeting: budget hierarchy
    Relationship('budget', 'annual_budget', LinkKind.elbow),
    Relationship('annual_budget', 'quarterly_budget', LinkKind.elbow),
    Relationship('quarterly_budget', 'monthly_budget', LinkKind.elbow),
    // Budgeting: period <-> budget
    Relationship('year', 'annual_budget', LinkKind.straight),
    Relationship('quarter', 'quarterly_budget', LinkKind.straight),
    Relationship('month', 'monthly_budget', LinkKind.straight),
    // Budgeting: budget -> rate / cost / expense
    Relationship('annual_budget', 'rate', LinkKind.curve),
    Relationship('annual_budget', 'cost', LinkKind.curve),
    Relationship('annual_budget', 'expense', LinkKind.curve),
    Relationship('quarterly_budget', 'cost', LinkKind.curve),
    Relationship('quarterly_budget', 'expense', LinkKind.curve),
    Relationship('monthly_budget', 'cost', LinkKind.curve),
    Relationship('monthly_budget', 'expense', LinkKind.curve),

    // People
    Relationship('value_stream', 'solution_train', LinkKind.elbow),
    Relationship('value_stream', 'agile_release_train', LinkKind.elbow),
    Relationship('solution_train', 'agile_release_train', LinkKind.elbow),
    Relationship('agile_release_train', 'team', LinkKind.vertical),
    Relationship('team', 'user', LinkKind.vertical),
    Relationship('agile_release_train', 'cost_per_point', LinkKind.curve),
    Relationship('team', 'cost_per_point', LinkKind.straight),

    // Goal Management
    Relationship(
      'solution_pi_objective',
      'program_pi_objective',
      LinkKind.elbow,
    ),
    Relationship('program_pi_objective', 'team_pi_objective', LinkKind.elbow),

    // Objectives & Key Results
    Relationship('ultimate_objective', 'strategic_objective', LinkKind.elbow),
    Relationship('strategic_objective', 'tactical_objective', LinkKind.elbow),
    Relationship('ultimate_objective', 'kr_ultimate', LinkKind.elbow),
    Relationship('kr_ultimate', 'indicator', LinkKind.straight),
    Relationship('indicator', 'kr_indicator', LinkKind.straight),
    Relationship('objective', 'kr_indicator', LinkKind.elbow),
    Relationship('strategic_objective', 'kr_strategic', LinkKind.elbow),
    Relationship('tactical_objective', 'kr_tactical', LinkKind.elbow),

    // Retrospectives
    Relationship('retrospective', 'feedback', LinkKind.elbow),
    Relationship('retrospective', 'action_item', LinkKind.elbow),
    Relationship('feedback', 'vote', LinkKind.straight),

    // Capacity Planning
    Relationship('work_allocation', 'demand', LinkKind.elbow),
    Relationship('work_allocation', 'availability', LinkKind.straight),

    // Test Management
    Relationship('test_plan', 'test_plan_run', LinkKind.straight),
    Relationship('test_case', 'test_case_run', LinkKind.straight),
    Relationship('test_step', 'test_step_run', LinkKind.straight),
    Relationship('test_plan', 'test_case', LinkKind.vertical),
    Relationship('test_case', 'test_step', LinkKind.vertical),
    Relationship('test_plan_run', 'test_case_run', LinkKind.vertical),
    Relationship('test_case_run', 'test_step_run', LinkKind.vertical),

    // Release / Risk
    Relationship('package', 'build', LinkKind.elbow),
    Relationship('risk', 'risk_action', LinkKind.elbow),

    // Product Management
    Relationship('solution', 'solution_version', LinkKind.elbow, dx: 12),
    Relationship('solution', 'product', LinkKind.elbow, dx: 12),
    Relationship('product', 'product_version', LinkKind.elbow, dx: 12),
    Relationship('product', 'component', LinkKind.elbow, dx: 12),
    Relationship('component', 'component_version', LinkKind.elbow, dx: 12),

    // Work and Plans
    Relationship('portfolio_epic', 'epic', LinkKind.elbow, dx: 12),
    Relationship('epic', 'feature', LinkKind.elbow, dx: 12),
    Relationship('feature', 'user_story', LinkKind.elbow, dx: 12),
    Relationship('feature', 'bug', LinkKind.elbow, dx: 12),
    Relationship('user_story', 'task', LinkKind.elbow, dx: 12),
    Relationship('work_item', 'key_milestone', LinkKind.elbow, dx: 10),
    Relationship('work_item', 'definition_of_done', LinkKind.elbow, dx: 10),
    Relationship('work_item', 'acceptance_criteria', LinkKind.elbow, dx: 10),
    Relationship('work_item', 'measurement', LinkKind.elbow, dx: 10),
    Relationship('work_item', 'personal_task', LinkKind.elbow, dx: 10),
    Relationship('work_item', 'requirement', LinkKind.elbow, dx: 10),
  ],
  timeboxes: const [
    Timebox('Solution Planning Interval', 68, 498, 654, 566, _ink),
    Timebox('Release (or Planning Interval)', 93, 527, 654, 590, _gray),
    Timebox('Team Iteration', 118, 556, 654, 605, _blue),
  ],
);
