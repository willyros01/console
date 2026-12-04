# Console — to-do list

Items waiting for Willy's go. Read this before any Console work.

1. (3 Dec 2026) Google Cloud "Today so far" once showed 0.34 h, then dropped to 0.12 h,
   which should never happen (today counts from Toronto midnight and can only rise).
   0.12 h was right (matched hck.txt, read straight from Google's counters).
   Plan: under "Today so far", show when the figure was read, and a short note whenever
   a project could not be read in full, so the next jump shows its cause on a screenshot.

2. (4 Dec 2026) cron-job.org card: DONE in 1.1.5 (Scheduled jobs card), with a helper-written note line on every card.

3. (4 Dec 2026) App Store figures — new source, and faster.
   - Apple's message in App Store Connect: "App Store Connect will stop generating new Trends
     reports in 2027". The Console's App Store card reads exactly those reports (daily sales
     reports), so it needs a new source before then: Apple's App Analytics reports.
   - Timeliness: on 4 Dec at 6:25 pm Apple's own Trends page already showed Dec 3, while the
     downloadable report for Dec 3 was still "not available yet" (asked at 3:40 pm and 6:20 pm).
     The Console must not lag Apple's own page: check which Apple source is the most current
     and use it. Report findings to Willy before building anything.
