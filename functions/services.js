import { createWaiterService } from './smart_waiter.js';
import { createTableService } from './table_service.js';
import { createMenuService } from './menu_service.js';
import { createOrderService } from './order_service.js';
import { createProcessingService } from './processing_service.js';
import { createStaffService } from './staff_service.js';
import { createHospitalityService } from './hospitality_service.js';
import { createLoyaltyService } from './loyalty_service.js';


export function createServices(db) {
  return { ...createWaiterService(db), ...createTableService(db, { durationMinutes: Number(process.env.TABLE_SESSION_MINUTES ?? 120) }),
  ...createMenuService(db), ...createOrderService(db),
  ...createProcessingService(db), ...createStaffService(db),
  ...createHospitalityService(db), ...createLoyaltyService(db) };
}
