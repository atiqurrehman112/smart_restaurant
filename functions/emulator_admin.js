// Keep Firestore Timestamp/FieldValue types consistent in local CLI helpers.
// This module exports no callable function.
export { initializeApp, getApps } from 'firebase-admin/app';
export { getFirestore, FieldValue } from 'firebase-admin/firestore';

export { getAuth } from 'firebase-admin/auth';
