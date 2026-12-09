// Imports jobs from official job APIs into our "jobs" collection.
//
// - Each provider is called at most once every SYNC_INTERVAL (6 h = 4/day,
//   the maximum Remotive asks for). The last call time is saved in MongoDB,
//   so server restarts don't trigger extra calls.
// - Imported jobs are upserted by (source, externalId): no duplicates.
// - Jobs that disappeared from the API (expired) are removed.
const Job = require('../../models/Job');
const SyncState = require('../../models/SyncState');
const { notifyCandidatesInBackground } = require('../../utils/newMatches');
const remotive = require('./remotive');
const jooble = require('./jooble');

const PROVIDERS = [remotive, jooble];

const HOUR = 60 * 60 * 1000;
// Never less than 6 hours (Remotive: max 4 calls a day)
const SYNC_INTERVAL =
  Math.max(6, Number(process.env.JOB_SYNC_INTERVAL_HOURS) || 6) * HOUR;

async function syncProvider(provider, { force = false } = {}) {
  if (!provider.isEnabled()) return { provider: provider.name, skipped: 'disabled' };

  const state = await SyncState.findOneAndUpdate(
    { provider: provider.name },
    { $setOnInsert: { provider: provider.name } },
    { upsert: true, returnDocument: 'after' }
  );

  const age = state.lastRunAt ? Date.now() - state.lastRunAt.getTime() : Infinity;
  if (!force && age < SYNC_INTERVAL) {
    return { provider: provider.name, skipped: 'too soon' };
  }

  // Save the call time BEFORE calling: a failed call also counts for the API
  state.lastRunAt = new Date();
  await state.save();

  try {
    const jobs = await provider.fetchJobs();

    // Jobs an admin closed stay closed (not reopened by the import)
    const blocked = new Set(
      await Job.find({ source: provider.name, blockedByAdmin: true }).distinct('externalId')
    );
    const feed = jobs.filter((job) => !blocked.has(job.externalId));

    let imported = 0;
    let updated = 0;
    let removed = 0;

    if (jobs.length > 0) {
      const result = await Job.bulkWrite(
        feed.map((job) => ({
          updateOne: {
            filter: { source: provider.name, externalId: job.externalId },
            update: {
              $set: { ...job, source: provider.name, status: 'open' },
            },
            upsert: true,
          },
        })),
        { ordered: false }
      );
      imported = result.upsertedCount;
      updated = result.modifiedCount;

      // Brand-new jobs: tell the candidates they match (background)
      const newIds = Object.values(result.upsertedIds || {});
      if (newIds.length) {
        const newJobs = await Job.find({ _id: { $in: newIds } });
        notifyCandidatesInBackground(newJobs);
      }

      // Not in the feed anymore = expired on the original site
      const ids = jobs.map((j) => j.externalId);
      const del = await Job.deleteMany({
        source: provider.name,
        externalId: { $nin: ids },
      });
      removed = del.deletedCount;
    }

    Object.assign(state, { lastStatus: 'ok', imported, updated, removed });
    await state.save();
    console.log(
      `[job-sync] ${provider.label}: ${jobs.length} jobs ` +
        `(+${imported} new, ${updated} updated, -${removed} removed)`
    );
    return { provider: provider.name, total: jobs.length, imported, updated, removed };
  } catch (error) {
    state.lastStatus = error.message;
    await state.save();
    console.error(`[job-sync] ${provider.label} failed:`, error.message);
    return { provider: provider.name, error: error.message };
  }
}

async function syncAll(options = {}) {
  const results = [];
  for (const provider of PROVIDERS) {
    results.push(await syncProvider(provider, options));
  }
  return results;
}

/** Old jobs created before "postedAt" existed: use their creation date. */
async function backfillPostedAt() {
  await Job.updateMany({ postedAt: { $exists: false } }, [
    { $set: { postedAt: '$createdAt' } },
  ]);
}

let timer = null;

/** Called once when the server starts. */
function startJobSync() {
  backfillPostedAt().catch((e) => console.error('[job-sync] backfill:', e.message));

  if (process.env.JOB_SYNC_ENABLED === 'false') {
    console.log('[job-sync] disabled (JOB_SYNC_ENABLED=false)');
    return;
  }

  const run = () =>
    syncAll().catch((e) => console.error('[job-sync] error:', e.message));

  run(); // does nothing if the last call was < 6 h ago
  // Check every hour; each provider is really called only every 6 h
  timer = setInterval(run, HOUR);
  timer.unref(); // don't keep the process alive just for this
}

module.exports = { syncAll, syncProvider, startJobSync, PROVIDERS };
