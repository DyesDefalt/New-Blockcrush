import { describe, expect, it } from 'vitest';
import { compareLeagueEntries } from '../src/finalizeSeason';
import {
  handleOptOutLeaderboard,
  handleReportPlayer,
  handleSetDisplayName,
  validateDisplayName,
} from '../src/moderation';
import {
  computeTargetPacerCount,
  determinePacerPhase,
  generatePacersForCohort,
} from '../src/pacerEngine';
import { seedPacersForCohort } from '../src/seedPacers';
import { InMemoryLeaderboardStore } from '../src/store';
import { LeagueEntryDoc, PACER_LABEL, getSeasonBoundsUtcMs } from '../src/types';

describe('PacerEngine & seedPacers', () => {
  const seasonId = '2026-W50';
  const cohortId = `${seasonId}_bronze_1`;
  const seasonStartMs = getSeasonBoundsUtcMs(seasonId).startsAt;

  it('computes lifecycle phases: cold_start (<20), hybrid (20-44), organic (>=45), off (DAU>=1000)', () => {
    expect(determinePacerPhase({ realPlayerCount: 0 })).toBe('cold_start');
    expect(determinePacerPhase({ realPlayerCount: 19 })).toBe('cold_start');
    expect(determinePacerPhase({ realPlayerCount: 20 })).toBe('hybrid');
    expect(determinePacerPhase({ realPlayerCount: 44 })).toBe('hybrid');
    expect(determinePacerPhase({ realPlayerCount: 45 })).toBe('organic');
    expect(determinePacerPhase({ realPlayerCount: 5, config: { globalDau: 1000 } })).toBe('off');
    expect(determinePacerPhase({ realPlayerCount: 5, config: { modeOverride: 'off' } })).toBe(
      'off',
    );

    expect(computeTargetPacerCount({ realPlayerCount: 10 })).toEqual({
      phase: 'cold_start',
      count: 25, // fills up to 35 total
    });
    expect(computeTargetPacerCount({ realPlayerCount: 25 })).toEqual({
      phase: 'hybrid',
      count: 5, // max 5 pacers
    });
    expect(computeTargetPacerCount({ realPlayerCount: 47 })).toEqual({
      phase: 'organic',
      count: 0,
    });
  });

  it('enforces max 1 Pacer in top 3, max 3 Pacers in top 10, static scores, Pacer-XX names, and hard-coded Pacer label', () => {
    const realScores = [18_000, 16_000, 14_000, 12_000, 10_000, 9_000, 8_000, 7_000, 6_000, 5_000];
    const { phase, pacers } = generatePacersForCohort({
      seasonId,
      cohortId,
      tier: 'bronze',
      realPlayerScores: realScores,
      seasonStartMs,
    });

    expect(phase).toBe('cold_start');
    expect(pacers).toHaveLength(25); // 10 real + 25 pacers = 35 total

    // Check strict naming, isBot, and hard-coded label
    for (let i = 0; i < pacers.length; i++) {
      const p = pacers[i];
      expect(p.displayName).toBe(`Pacer-${String(i + 1).padStart(2, '0')}`);
      expect(p.isBot).toBe(true);
      expect(p.pacerLabel).toBe(PACER_LABEL);
      expect(p.playerDoc.botProfile?.label).toBe('Pacer');
      expect(p.score).toBeGreaterThanOrEqual(50);
      expect(p.score).toBeLessThanOrEqual(35_000);
    }

    // Static determinism across repeated calls for the same season
    const again = generatePacersForCohort({
      seasonId,
      cohortId,
      tier: 'bronze',
      realPlayerScores: realScores,
      seasonStartMs,
    });
    expect(again.pacers.map((p) => p.score)).toEqual(pacers.map((p) => p.score));

    // Combine real players + pacers and verify top 3 and top 10 caps!
    const combined: LeagueEntryDoc[] = [
      ...realScores.map((score, i) => ({
        entryId: `${seasonId}_real-${i}`,
        seasonId,
        cohortId,
        uid: `real-${i}`,
        mode: 'classic' as const,
        score,
        lines: 20,
        rescues: 0,
        durationMs: 60_000,
        submittedAt: seasonStartMs + 5000 + i,
        replayHash: 'h',
        replayStatus: 'verified' as const,
        replayValidated: true,
        isBot: false,
        flagged: false,
      })),
      ...pacers.map((p) => p.entryDoc),
    ];

    combined.sort(compareLeagueEntries);
    const pacersInTop3 = combined.slice(0, 3).filter((e) => e.isBot).length;
    const pacersInTop10 = combined.slice(0, 10).filter((e) => e.isBot).length;
    expect(pacersInTop3).toBeLessThanOrEqual(1);
    expect(pacersInTop10).toBeLessThanOrEqual(3);
  });

  it('reconciles pacers cleanly in seedPacersForCohort from cold_start -> hybrid -> organic', async () => {
    const store = new InMemoryLeaderboardStore();
    const cohort = {
      cohortId,
      seasonId,
      tier: 'bronze' as const,
      memberCount: 5,
      createdAt: seasonStartMs,
    };
    await store.setCohort(cohort);

    const addHumans = async (from: number, to: number) => {
      for (let i = from; i <= to; i++) {
        await store.setLeagueEntry({
          entryId: `${seasonId}_u${i}`,
          seasonId,
          cohortId,
          uid: `u${i}`,
          mode: 'classic',
          score: 5000 + i * 200,
          lines: 10,
          rescues: 0,
          durationMs: 40_000,
          submittedAt: seasonStartMs + i * 100,
          replayHash: 'r',
          replayStatus: 'verified',
          replayValidated: true,
          isBot: false,
          flagged: false,
        });
      }
    };

    await addHumans(1, 5);
    const cold = await seedPacersForCohort(store, cohort);
    expect(cold.phase).toBe('cold_start');
    expect(cold.totalPacers).toBe(30); // 5 + 30 = 35

    await addHumans(6, 25);
    const hybrid = await seedPacersForCohort(store, cohort);
    expect(hybrid.phase).toBe('hybrid');
    expect(hybrid.totalPacers).toBe(5);
    expect(hybrid.pacersRemoved).toBe(25);

    await addHumans(26, 45);
    const organic = await seedPacersForCohort(store, cohort);
    expect(organic.phase).toBe('organic');
    expect(organic.totalPacers).toBe(0);
    expect(organic.pacersRemoved).toBe(5);
  });
});

describe('Moderation (displayName, optOut, reportPlayer)', () => {
  const NOW_MS = Date.UTC(2026, 11, 9, 5, 0, 0);

  it('validates display names and blocks length>14, URLs, phone numbers, profanity, and impersonation', () => {
    expect(validateDisplayName('KuboHero_99').valid).toBe(true);
    expect(validateDisplayName('Raka 07').valid).toBe(true);

    expect(validateDisplayName('ThisNameIsWayTooLong').reason).toBe('too_long');
    expect(validateDisplayName('http://x.co').reason).toBe('url_not_allowed');
    expect(validateDisplayName('visit.com').reason).toBe('url_not_allowed');
    expect(validateDisplayName('08123456789').reason).toBe('phone_not_allowed');
    expect(validateDisplayName('0812-345-678').reason).toBe('phone_not_allowed');
    expect(validateDisplayName('f4ckYou').reason).toBe('profanity');
    expect(validateDisplayName('Anjing12').reason).toBe('profanity');
    expect(validateDisplayName('Pacer-01').reason).toBe('impersonation');
    expect(validateDisplayName('AdminKubo').reason).toBe('impersonation');
    expect(validateDisplayName('KuboSnap').reason).toBe('impersonation');

    // RT-14: Leetspeak & separator-evasion impersonation variants MUST be rejected
    expect(validateDisplayName('P4cer-01').reason).toBe('impersonation');
    expect(validateDisplayName('P4c3r').reason).toBe('impersonation');
    expect(validateDisplayName('P_a_c_e_r_01').reason).toBe('impersonation');
    expect(validateDisplayName('P@cer01').reason).toBe('impersonation');
    expect(validateDisplayName('Adm1n').reason).toBe('impersonation');
    expect(validateDisplayName('4dm1n_1').reason).toBe('impersonation');
    expect(validateDisplayName('Kub0Snap').reason).toBe('impersonation');
    expect(validateDisplayName('Kub0_Sn4p').reason).toBe('impersonation');
    expect(validateDisplayName('M0d-01').reason).toBe('impersonation');
    expect(validateDisplayName('D3v_7').reason).toBe('impersonation');
    expect(validateDisplayName('$taff').reason).toBe('impersonation');
    expect(validateDisplayName('5upp0rt').reason).toBe('impersonation');
    expect(validateDisplayName('0ff1c14l').reason).toBe('impersonation');

    // Legitimate non-impersonating names remain allowed
    expect(validateDisplayName('Player-1000').valid).toBe(true);
    expect(validateDisplayName('Modest_1').valid).toBe(true);
    expect(validateDisplayName('SpaceRace').valid).toBe(true);
  });

  it('enforces daily caps and returns wire-parity response payloads (RT-01): setDisplayName (3/day), optOutLeaderboard (5/day), reportPlayer (10/day)', async () => {
    const store = new InMemoryLeaderboardStore();

    // setDisplayName 3/day
    for (let i = 1; i <= 3; i++) {
      const r = await handleSetDisplayName(store, 'u1', `PlayerA${i}`, NOW_MS);
      expect(r.ok).toBe(true);
      expect(r.displayName).toBe(`PlayerA${i}`);
    }
    await expect(handleSetDisplayName(store, 'u1', 'PlayerA4', NOW_MS)).rejects.toMatchObject({
      code: 'resource-exhausted',
    });

    // optOutLeaderboard 5/day
    for (let i = 1; i <= 5; i++) {
      const r = await handleOptOutLeaderboard(store, 'u1', i % 2 === 1, NOW_MS);
      expect(r.ok).toBe(true);
      expect(r.leaderboardOptOut).toBe(i % 2 === 1);
    }
    await expect(handleOptOutLeaderboard(store, 'u1', false, NOW_MS)).rejects.toMatchObject({
      code: 'resource-exhausted',
    });

    // reportPlayer blocks self-report, returns { reported: true, ok: true, reportId }, and enforces 10/day
    await expect(
      handleReportPlayer(store, 'u1', { targetUid: 'u1', reason: 'cheating' }, NOW_MS),
    ).rejects.toMatchObject({ code: 'invalid-argument' });

    for (let i = 1; i <= 10; i++) {
      const rep = await handleReportPlayer(
        store,
        'u1',
        { targetUid: `target-${i}`, reason: 'inappropriate_name', notes: 'spam name' },
        NOW_MS,
      );
      expect(rep.reported).toBe(true);
      expect(rep.ok).toBe(true);
      expect(rep.reportId).toMatch(/^rep_/);
    }
    await expect(
      handleReportPlayer(
        store,
        'u1',
        { targetUid: 'target-11', reason: 'cheating' },
        NOW_MS,
      ),
    ).rejects.toMatchObject({ code: 'resource-exhausted' });
    expect((await store.listReports()).length).toBe(10);
  });

  it('writes zero undefined keys in reportPlayer when details/notes are omitted, null, or blank (Critical #2)', async () => {
    const store = new InMemoryLeaderboardStore();

    // Omitted details/notes (matches LeagueScreen calling reportPlayer without notes)
    const r1 = await handleReportPlayer(
      store,
      'u-reporter',
      { targetUid: 'u-target-1', reason: 'cheating' },
      NOW_MS,
    );
    expect(r1.reported).toBe(true);

    // Explicit null notes/details
    const r2 = await handleReportPlayer(
      store,
      'u-reporter',
      { targetUid: 'u-target-2', reason: 'other', notes: null, details: null },
      NOW_MS + 1000,
    );
    expect(r2.reported).toBe(true);

    // Whitespace-only details/notes
    const r3 = await handleReportPlayer(
      store,
      'u-reporter',
      { targetUid: 'u-target-3', reason: 'inappropriate_name', details: '   ', notes: '  ' },
      NOW_MS + 2000,
    );
    expect(r3.reported).toBe(true);

    // Non-empty trimmed details
    const r4 = await handleReportPlayer(
      store,
      'u-reporter',
      { targetUid: 'u-target-4', reason: 'cheating', notes: '  suspicious score  ' },
      NOW_MS + 3000,
    );
    expect(r4.reported).toBe(true);

    const reports = await store.listReports();
    expect(reports).toHaveLength(4);
    for (const rep of reports) {
      for (const [k, v] of Object.entries(rep)) {
        expect(v, `Report ${rep.reportId} has undefined key ${k}`).not.toBeUndefined();
      }
    }

    const byId = new Map(reports.map((r) => [r.reportId, r]));
    expect(Object.prototype.hasOwnProperty.call(byId.get(r1.reportId), 'details')).toBe(false);
    expect(Object.prototype.hasOwnProperty.call(byId.get(r2.reportId), 'details')).toBe(false);
    expect(Object.prototype.hasOwnProperty.call(byId.get(r3.reportId), 'details')).toBe(false);
    expect(byId.get(r4.reportId)?.details).toBe('suspicious score');
  });
});
