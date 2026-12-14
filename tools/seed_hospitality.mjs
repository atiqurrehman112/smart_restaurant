import { localDatabase, demoRestaurantId } from './local_table_tools.mjs';
import { defaultLoyaltySettings } from '../functions/loyalty_service.js';
import { FieldValue } from '../functions/emulator_admin.js';
const db=localDatabase();
try {
  await db.runTransaction(async tx=>{
    const root=db.doc(`restaurants/${demoRestaurantId}`),ref=root.collection('loyaltySettings').doc('current');
    const [restaurant,item,old]=await tx.getAll(root,root.collection('menuItems').doc(defaultLoyaltySettings.menuItemId),ref);
    if(!restaurant.exists || !item.exists)throw Error('Seed the local restaurant/menu first.');
    if(!old.exists)tx.create(ref,{...defaultLoyaltySettings,updatedAt:FieldValue.serverTimestamp()});
  });
  console.log('Local loyalty settings ready. Existing settings, balances and history preserved.');
} finally { await db.terminate(); }
