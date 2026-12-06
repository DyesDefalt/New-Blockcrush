import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import {
  FirestoreLeaderboardStore,
  LeaderboardStore,
  UserDataDeletionSummary,
} from './store';
import { FUNCTIONS_REGION } from './types';

export type AuthUserDeleter = (uid: string) => Promise<void>;

export interface DeleteUserDataResponse {
  readonly deleted: true;
  readonly ok: true;
  readonly uid: string;
  readonly authDeleted: true;
  readonly retainedBanRecord: boolean;
  readonly summary: UserDataDeletionSummary;
}

/**
 * Pure, testable implementation of `deleteUserData` (`RT-04`):
 * - Deletes `players/{uid}`, all `entries` where `uid == uid`, all `daily/{date}/entries/{uid}`,
 *   all `replays_private` where `uid == uid`, and all `players_private/{uid}/pending_rewards/*`.
 * - For `players_private/{uid}`: if `banned === true`, overwrites with ONLY
 *   `{ banned: true, scrubbed: true, deletedAt }`; otherwise deletes the document completely.
 * - Deletes the Firebase Auth account via `deleteAuthUser(uid)`.
 */
export async function handleDeleteUserData(params: {
  store: LeaderboardStore;
  authUid: string | null | undefined;
  deleteAuthUser: AuthUserDeleter;
  nowMs?: number;
}): Promise<DeleteUserDataResponse> {
  const { store, authUid, deleteAuthUser } = params;
  const nowMs = params.nowMs ?? Date.now();

  if (!authUid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }

  const summary = await store.deleteUserDataRecords(authUid, nowMs);
  await deleteAuthUser(authUid);

  return {
    deleted: true,
    ok: true,
    uid: authUid,
    authDeleted: true,
    retainedBanRecord: summary.playerPrivateAction === 'scrubbed_banned',
    summary,
  };
}

async function deleteFirebaseAuthUser(uid: string): Promise<void> {
  try {
    await getAuth().deleteUser(uid);
  } catch (err) {
    const code = (err as { code?: string } | null)?.code;
    if (code === 'auth/user-not-found') {
      return;
    }
    throw err;
  }
}

export const deleteUserData = onCall(
  {
    region: FUNCTIONS_REGION,
    enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== 'true',
  },
  async (request) => {
    const store = new FirestoreLeaderboardStore(getFirestore());
    return handleDeleteUserData({
      store,
      authUid: request.auth?.uid,
      deleteAuthUser: deleteFirebaseAuthUser,
    });
  },
);
