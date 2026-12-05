import { getApps, initializeApp } from 'firebase-admin/app';

if (getApps().length === 0) {
  initializeApp();
}

export { submitRun } from './submitRun';
export { getLeaderboard } from './getLeaderboard';
export { finalizeSeason } from './finalizeSeason';
export { seedPacers } from './seedPacers';
export { setDisplayName, optOutLeaderboard, reportPlayer } from './moderation';
