// ─── Motivation Bank ─────────────────────────────────────────────────────────
// Three tiers of notification content, mixed intelligently by the coach
// rather than just randomly shuffling one flat list:
//
// 1. brutalQuotes — accountability, used when you're behind on the daily goal.
//    Stays honest about what's at stake without becoming repetitive. Each
//    entry is a distinct angle (competition, calendar, subject-specific,
//    identity) so back-to-back nudges on the same day don't feel like
//    copy-paste.
//
// 2. gentleNudges — lower-intensity prompts for days with some progress but
//    not quite the goal. Less threatening, more directional.
//
// 3. streakProtectors — used when a long streak (7+ days) is at risk.
//    Acknowledges the work done, not just the gap to fill.
//
// The coach picks from the appropriate list based on context, then appends
// a personalized "X min left / day N streak" suffix at schedule time.

final List<Map<String, String>> brutalQuotes = [
  {
    "title": "Still slacking?",
    "body": "2.5 lakh candidates are solving sets right now. Open the app."
  },
  {
    "title": "Comfort kills percentiles.",
    "body": "You're actively choosing to skip work. Your dream IIM is slipping."
  },
  {
    "title": "No study. No IIM.",
    "body": "Simple equation. You skipped today. Someone else didn't."
  },
  {
    "title": "QA won't fix itself.",
    "body": "Every unsolved set today is a wrong answer in January."
  },
  {
    "title": "January is coming.",
    "body": "That scorecard doesn't care about your excuses. Study or suffer."
  },
  {
    "title": "BLACKI doesn't wait.",
    "body": "Bangalore. Lucknow. Ahmedabad. All filling up without you."
  },
  {
    "title": "You chose comfort.",
    "body": "The topper who beats you to a call also had a bad day. They studied anyway."
  },
  {
    "title": "CAT is 3 hours.",
    "body": "You can't sit for 3 hours if you won't sit for 1 hour today."
  },
  {
    "title": "DILR isn't optional.",
    "body": "The section that kills most aspirants is the one you're avoiding right now."
  },
  {
    "title": "Rank lists don't lie.",
    "body": "The people above you on that list studied on days like today."
  },
  {
    "title": "Time you don't log is gone.",
    "body": "No partial credit. No makeup sessions. Today's hours don't roll over."
  },
  {
    "title": "Your mock scores showed it.",
    "body": "The gap isn't mysterious. It's the sessions you didn't do. Fix it today."
  },
];

final List<Map<String, String>> gentleNudges = [
  {
    "title": "Good start. Not done yet.",
    "body": "You've put in some time. Finish what you started."
  },
  {
    "title": "One more push.",
    "body": "You're close to today's target. Don't leave it on the table."
  },
  {
    "title": "The second half matters.",
    "body": "Most aspirants stop here. You don't have to."
  },
  {
    "title": "Gap's still closable.",
    "body": "You've made progress today. A bit more and the streak stays clean."
  },
  {
    "title": "Keep the momentum.",
    "body": "You showed up today. That's half the battle. Finish the other half."
  },
  {
    "title": "15 more minutes.",
    "body": "That's all it takes to hit your target. You've done harder things."
  },
  {
    "title": "Don't leave it here.",
    "body": "You're in a good rhythm today. Keep going before it cools off."
  },
];

final List<Map<String, String>> streakProtectors = [
  {
    "title": "Don't break the chain.",
    "body": "You've built something real. One bad day erases the pattern — don't let it."
  },
  {
    "title": "Your streak is at risk.",
    "body": "Days of consistent work. Don't let today be the one you regret."
  },
  {
    "title": "You've earned this streak.",
    "body": "Protect it. One session. That's all it costs."
  },
  {
    "title": "Streaks compound.",
    "body": "Every day you protect it, the next one gets easier to protect. Keep it alive."
  },
  {
    "title": "Don't reset to zero.",
    "body": "You know how hard it was to build this. Don't make yourself rebuild it."
  },
];

// 4. morningFuel — fires before ~11am. The day hasn't been "wasted" yet, so
// the tone is forward-looking and energizing rather than accusatory —
// setting intention for the day, not punishing a failure that hasn't
// happened.
final List<Map<String, String>> morningFuel = [
  {
    "title": "Set the tone early.",
    "body": "One session before noon and the rest of the day feels optional. Do it now."
  },
  {
    "title": "Fresh page. Use it.",
    "body": "Nothing's been wasted yet today. That's rare. Open the app before it's not."
  },
  {
    "title": "Morning hours are undefended.",
    "body": "No meetings, no excuses yet. This is the easiest hour you'll get all day."
  },
  {
    "title": "Start before the day starts deciding for you.",
    "body": "The longer you wait, the more today looks like yesterday. Go first."
  },
  {
    "title": "Bank it early.",
    "body": "A session done by 9am is a session you never have to think about again today."
  },
  {
    "title": "Quiet hours won't last.",
    "body": "This is the calmest the day will be. Use it for the hardest section."
  },
];

// 5. eveningAccountability — fires after 6pm when almost nothing's been
// logged. Higher urgency than the default brutal tier: the day is
// genuinely running out, not just "behind schedule."
final List<Map<String, String>> eveningAccountability = [
  {
    "title": "The day is almost gone.",
    "body": "Not behind — nearly out of hours. Whatever you're going to do today, do it now."
  },
  {
    "title": "Zero, with the sun down.",
    "body": "This is how a skipped day actually happens. Not one decision — hours of postponing."
  },
  {
    "title": "Last real window today.",
    "body": "After tonight, today's target is just gone. No makeup session tomorrow fixes that."
  },
  {
    "title": "You said 'later.' It's later.",
    "body": "Whatever excuse worked at 2pm doesn't work at 8pm. Open the app."
  },
  {
    "title": "Tonight decides today.",
    "body": "One session now still saves the day. An hour from now, it might not."
  },
];

// 6. examCountdown — used whenever the exam is within 30 days. Deliberately
// doesn't hardcode a day count in the text itself (the caller appends the
// actual "N days to exam" as a suffix at schedule time) — these just need
// to carry real proximity urgency in the copy.
final List<Map<String, String>> examCountdown = [
  {
    "title": "This is the final stretch.",
    "body": "Every remaining day is now worth more than the ones before it. Don't waste one."
  },
  {
    "title": "No more 'next week'.",
    "body": "There isn't a next week left to fix this in. Only today, and days like it."
  },
  {
    "title": "The gap has to close now.",
    "body": "Whatever's weak has to get fixed in the days left, not eventually."
  },
  {
    "title": "You don't get these days back.",
    "body": "This close to the exam, a skipped day is a skipped percentile point."
  },
  {
    "title": "Taper later. Not yet.",
    "body": "This is still push territory. Rest comes after the exam, not before it."
  },
  {
    "title": "The countdown doesn't pause.",
    "body": "It didn't wait for you to feel ready before. It's not waiting now either."
  },
];

// 7. weekendWarrior — Saturday/Sunday specific. Weekends are prime study
// time for most aspirants (no classes/work), so the framing is "this is
// your real advantage day," not generic accountability.
final List<Map<String, String>> weekendWarrior = [
  {
    "title": "This is your unfair advantage.",
    "body": "No classes, no meetings. Aspirants with real jobs would kill for this weekend."
  },
  {
    "title": "Weekdays don't have this much room.",
    "body": "You'll never have more free hours this week than you do right now."
  },
  {
    "title": "Weekends decide the week.",
    "body": "Whatever you build today carries you through five busier days. Don't skip it."
  },
  {
    "title": "Everyone else is resting.",
    "body": "That's exactly why this is the day that separates you. Use it."
  },
  {
    "title": "Monday-you needs this.",
    "body": "A weekend spent studying means a Monday that isn't already behind."
  },
];
