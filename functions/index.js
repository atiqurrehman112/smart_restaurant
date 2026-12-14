import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { createTableService } from './table_service.js';
import { createMenuService } from './menu_service.js';
import { createOrderService } from './order_service.js';
import { createProcessingService } from './processing_service.js';
import { createStaffService } from './staff_service.js';
import { checkAuthAccount } from './staff_security.js';
import { createHospitalityService } from './hospitality_service.js';
import { createLoyaltyService } from './loyalty_service.js';

// Emulator execution fails closed if either dependency points outside loopback.
if (process.env.FUNCTIONS_EMULATOR === 'true') {
  // Functions-only CLI discovery doesn't inherit parent service variables.
  // An explicit local-only flag links it to the already-running development suite.
  if (process.env.TABLE_EMULATOR_LINK === 'existing-development-suite' &&
      process.env.GCLOUD_PROJECT === 'demo-smart-restaurant') {
    process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8085';
    process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
  }
  const ports = { 'demo-smart-restaurant': [8085, 9099], 'demo-smart-restaurant-tests': [8086, 9098] }[process.env.GCLOUD_PROJECT];
  if (!ports || process.env.FIRESTORE_EMULATOR_HOST !== `127.0.0.1:${ports[0]}` ||
      process.env.FIREBASE_AUTH_EMULATOR_HOST !== `127.0.0.1:${ports[1]}`) {
    throw Error('The explicit demo project and matching local Auth/Firestore endpoints are required.');
  }
}
initializeApp();
const service = { ...createTableService(getFirestore(), { durationMinutes: Number(process.env.TABLE_SESSION_MINUTES ?? 120) }),
  ...createMenuService(getFirestore()), ...createOrderService(getFirestore()),
  ...createProcessingService(getFirestore()), ...createStaffService(getFirestore()),
  ...createHospitalityService(getFirestore()), ...createLoyaltyService(getFirestore()) };
const callable = name => onCall({ region: 'us-central1', maxInstances: 5, timeoutSeconds: 30 }, async request => {
  try { await checkAuthAccount(request.auth); return await service[name](request.auth, request.data); }
  catch (error) {
    if (error instanceof HttpsError) throw error;
    // Never log the request, QR reference or raw database exceptions.
    throw new HttpsError('internal', 'The request could not be confirmed. Check your connection and retry.');
  }
});
export const createRestaurantTable = callable('createRestaurantTable');
export const updateRestaurantTable = callable('updateRestaurantTable');
export const rotateTableQr = callable('rotateTableQr');
export const connectTableSession = callable('connectTableSession');
export const validateTableSession = callable('validateTableSession');
export const endTableSession = callable('endTableSession');
export const revokeTableSession = callable('revokeTableSession');
export const listRestaurantTables = callable('listRestaurantTables');
export const saveMenuItem = callable('saveMenuItem');
export const saveMenuCategory = callable('saveMenuCategory');
export const saveOrderingSettings = callable('saveOrderingSettings');
export const createCheckoutQuote = callable('createCheckoutQuote');
export const submitOrder = callable('submitOrder');
export const getOrderOutcome = callable('getOrderOutcome');

export const transitionOrder = callable('transitionOrder');
export const confirmRestaurantPayment = callable('confirmRestaurantPayment');
export const getOperationsContext = callable('getOperationsContext');
export const saveOperationsSettings = callable('saveOperationsSettings');
export const inviteRestaurantStaff = callable('inviteRestaurantStaff');
export const setStaffAccess = callable('setStaffAccess');
export const createWaiterRequest = callable('createWaiterRequest');
export const updateWaiterRequest = callable('updateWaiterRequest');
export const submitCustomerReview = callable('submitCustomerReview');
export const saveLoyaltySettings = callable('saveLoyaltySettings');
export const redeemLoyaltyReward = callable('redeemLoyaltyReward');
export const fulfilLoyaltyReward = callable('fulfilLoyaltyReward');
