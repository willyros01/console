# Console — to-do list

Items waiting for Willy's go. Read this before any Console work.

1. (3 Dec 2026) Google Cloud "Today so far" once showed 0.34 h, then dropped to 0.12 h,
   which should never happen (today counts from Toronto midnight and can only rise).
   0.12 h was right (matched hck.txt, read straight from Google's counters).
   Plan: under "Today so far", show when the figure was read, and a short note whenever
   a project could not be read in full, so the next jump shows its cause on a screenshot.

2. (4 Dec 2026) cron-job.org card: for each job, last run time, passed or failed, how long it took.
   Needs a cron-job.org API key (cron-job.org, Settings, API) — none exists yet; the keys inside
   cron-job.org jobs are GitHub keys and cannot read cron-job.org. Free key allows 100 reads a day,
   so the helper reads the job list every 30 minutes (48 a day) and keeps it; the app reads the helper's copy.
