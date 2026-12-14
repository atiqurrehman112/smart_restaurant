import { createHash } from 'node:crypto';
import { input, validId, text, integer, boolean, fail, stamp, rate, activeSession } from './commerce_security.js';
import { staffActor, membership } from './staff_security.js';
import { registered } from './hospitality_service.js';
import { hospitalityNotice } from './hospitality_notifications.js';

const hash=value=>createHash('sha256').update(JSON.stringify(value)).digest('hex');
const emptyStats={earnedOrders:0,earnedStamps:0,spentStamps:0,issuedRewards:0,pendingRewards:0,fulfilledRewards:0};
export const defaultLoyaltySettings={enabled:true,requiredStamps:5,minimumTotalMinor:0,currency:'PKR',
  rewardName:'A drink on us',description:'One complimentary drink, fulfilled separately by restaurant staff.',menuItemId:'drink-mint',version:1};

// Read before any order transaction writes. Guest earnings stay with the same
// UID on linking; linking itself never awards or backfills stamps.
export async function prepareLoyaltyEarn(tx,db,order) {
  const root=db.doc(`restaurants/${order.restaurantId}`),accountRef=root.collection('loyaltyAccounts').doc(order.customerUid);
  const ledgerRef=db.doc(`loyaltyTransactions/earn-${order.id}`);
  const statsRef=db.doc(`restaurantLoyaltyStats/${order.restaurantId}`);
  const [settingsDoc,accountDoc,ledger,restaurant,statsDoc]=await tx.getAll(root.collection('loyaltySettings').doc('current'),accountRef,ledgerRef,root,statsRef);
  const stats={...emptyStats,...statsDoc.data()};
  const settings=settingsDoc.data(),old=accountDoc.data()??{balance:0,totalEarned:0,totalSpent:0};
  if(!settings?.enabled || !restaurant.data()?.active || order.currency!==settings.currency || order.totalMinor<settings.minimumTotalMinor || ledger.exists)return ()=>{};
  integer(old.balance,100000000);integer(settings.requiredStamps,50,1);
  return ()=>{
    tx.set(statsRef,{...stats,restaurantId:order.restaurantId,earnedOrders:stats.earnedOrders+1,earnedStamps:stats.earnedStamps+1,updatedAt:stamp()});
    tx.set(accountRef,{restaurantId:order.restaurantId,customerUid:order.customerUid,balance:old.balance+1,
      totalEarned:old.totalEarned+1,totalSpent:old.totalSpent,updatedAt:stamp()});
    tx.create(ledgerRef,{id:ledgerRef.id,restaurantId:order.restaurantId,customerUid:order.customerUid,
      type:'earn',stamps:1,balanceAfter:old.balance+1,orderId:order.id,orderNumber:order.orderNumber,createdAt:stamp()});
    const reference={...order,id:order.id};
    hospitalityNotice(tx,db,reference,'stamp_earned','loyalty');
    if(old.balance<settings.requiredStamps && old.balance+1>=settings.requiredStamps)
      hospitalityNotice(tx,db,reference,'reward_unlocked','loyalty');
  };
}

// Re-read both records in the same transaction as the policy or debit.
async function eligibleItem(tx, root, item) {
  if (!item?.available || item.archived || item.restaurantId !== root.id ||
      !validId(item.categoryId) || item.options.some(option => option.kind === 'size')) return false;
  const category = (await tx.get(root.collection('menuCategories').doc(item.categoryId))).data();
  return category?.archived === false && category.restaurantId === root.id;
}

export function createLoyaltyService(db,{clock=Date.now}={}) {
  return {
    async saveLoyaltySettings(auth,data) {
      const user=await staffActor(db,auth,['admin']);
      input(data,['enabled','requiredStamps','minimumTotalMinor','rewardName','description','menuItemId']);
      const value={enabled:boolean(data.enabled),requiredStamps:integer(data.requiredStamps,50,1),
        minimumTotalMinor:integer(data.minimumTotalMinor,100000000),rewardName:text(data.rewardName,80),
        description:text(data.description,300),menuItemId:data.menuItemId,currency:'PKR'};
      if(!validId(value.menuItemId))fail('invalid-argument','Choose a bundled-menu reward item.');
      await db.runTransaction(async tx=>{
        await membership(tx,db,user);
        const root=db.doc(`restaurants/${user.restaurantId}`),ref=root.collection('loyaltySettings').doc('current');
        const [old,itemDoc]=await tx.getAll(ref,root.collection('menuItems').doc(value.menuItemId));
        const item=itemDoc.data();
        if (value.enabled && !await eligibleItem(tx,root,item)) fail('failed-precondition','Choose an available item in an active category with no required size. Extras are not included.');
        tx.set(ref,{...value,version:(old.data()?.version??0)+1,updatedAt:stamp()});
        tx.create(db.collection('auditLogs').doc(),{restaurantId:user.restaurantId,actorUid:user.uid,action:'loyalty.settings',createdAt:stamp()});
      });
      return {saved:true};
    },
    async redeemLoyaltyReward(auth,data) {
      const user=registered(auth);input(data,['restaurantId','sessionId','configVersion','key']);
      if(![data.restaurantId,data.sessionId,data.key].every(validId))fail('invalid-argument','Use a verified restaurant/table session and retry key.');
      integer(data.configVersion,Number.MAX_SAFE_INTEGER,1);
      await rate(db,user.uid,'reward-redeem',12,clock());
      const fingerprint=hash([data.restaurantId,data.sessionId,data.configVersion]);
      const attempt=db.doc(`_redemptionAttempts/${hash([user.uid,data.key])}`),ref=db.collection('rewardRedemptions').doc();
      const id=await db.runTransaction(async tx=>{
        const previous=(await tx.get(attempt)).data();
        if(previous){if(previous.fingerprint!==fingerprint)fail('already-exists','This retry key belongs to another redemption.');return previous.redemptionId;}
        const root=db.doc(`restaurants/${data.restaurantId}`),accountRef=root.collection('loyaltyAccounts').doc(user.uid);
        const lock=db.doc(`_rewardLocks/${hash([data.restaurantId,user.uid])}`),pending=(await tx.get(lock)).data();
        const existing=pending ? (await tx.get(db.doc(`rewardRedemptions/${pending.redemptionId}`))).data() : null;
        if(existing?.status==='pending'){
          tx.create(attempt,{uid:user.uid,fingerprint,redemptionId:existing.id,createdAt:stamp()});return existing.id;
        }
        const dining=await activeSession(tx,db,user.uid,data.restaurantId,data.sessionId,clock());
        const [settingsDoc,accountDoc]=await tx.getAll(root.collection('loyaltySettings').doc('current'),accountRef);
        const settings=settingsDoc.data(),account=accountDoc.data();
        if(!settings?.enabled || settings.version!==data.configVersion)fail('failed-precondition','Reward settings changed or rewards are paused. Refresh and confirm again.');
        integer(settings.requiredStamps,50,1);
        if(!account || account.balance<settings.requiredStamps)fail('failed-precondition','You do not have enough stamps.');
        integer(account.balance,100000000);integer(account.totalSpent,100000000);
        const item=(await tx.get(root.collection('menuItems').doc(settings.menuItemId))).data();
        if (!await eligibleItem(tx,root,item)) fail('failed-precondition','The configured reward item is unavailable. Your stamps are kept.');
        const statsRef=db.doc(`restaurantLoyaltyStats/${data.restaurantId}`),stats={...emptyStats,...(await tx.get(statsRef)).data()};
        const record={id:ref.id,restaurantId:data.restaurantId,restaurantName:dining.restaurant.name,
          tableId:dining.session.tableId,tableLabel:dining.table.label,sessionId:data.sessionId,customerUid:user.uid,
          rewardName:settings.rewardName,description:settings.description,menuItemId:settings.menuItemId,itemName:item.name,
          costStamps:settings.requiredStamps,configVersion:settings.version,status:'pending',createdAt:stamp(),updatedAt:stamp()};
        const balance=account.balance-settings.requiredStamps;
        tx.update(accountRef,{balance,totalSpent:account.totalSpent+settings.requiredStamps,updatedAt:stamp()});
        tx.create(db.doc(`loyaltyTransactions/redeem-${ref.id}`),{id:`redeem-${ref.id}`,restaurantId:data.restaurantId,
          customerUid:user.uid,type:'redeem',stamps:-settings.requiredStamps,balanceAfter:balance,redemptionId:ref.id,createdAt:stamp()});
        tx.create(ref,record);tx.set(lock,{redemptionId:ref.id});
        tx.set(statsRef,{...stats,restaurantId:data.restaurantId,issuedRewards:stats.issuedRewards+1,pendingRewards:stats.pendingRewards+1,spentStamps:stats.spentStamps+settings.requiredStamps,updatedAt:stamp()});
        tx.create(attempt,{uid:user.uid,fingerprint,redemptionId:ref.id,createdAt:stamp()});
        hospitalityNotice(tx,db,record,'reward_redeemed','redemption',['admin','waiter']);
        return ref.id;
      });
      return {redemptionId:id};
    },
    async fulfilLoyaltyReward(auth,data) {
      const user=await staffActor(db,auth,['admin','waiter']);input(data,['id']);
      if(!validId(data.id))fail('invalid-argument','Choose a valid reward.');
      return db.runTransaction(async tx=>{
        await membership(tx,db,user);
        const ref=db.doc(`rewardRedemptions/${data.id}`),record=(await tx.get(ref)).data();
        if(!record || record.restaurantId!==user.restaurantId)fail('permission-denied','This reward is not assigned to your restaurant.');
        if(record.status==='fulfilled')return {applied:false};
        if(record.status!=='pending')fail('failed-precondition','This reward is not pending.');
        const statsRef=db.doc(`restaurantLoyaltyStats/${user.restaurantId}`),stats={...emptyStats,...(await tx.get(statsRef)).data()};
        tx.update(ref,{status:'fulfilled',fulfilledAt:stamp(),updatedAt:stamp(),staffUid:user.uid,staffRole:user.role});
        tx.set(statsRef,{...stats,restaurantId:user.restaurantId,pendingRewards:Math.max(0,stats.pendingRewards-1),fulfilledRewards:stats.fulfilledRewards+1,updatedAt:stamp()});
        tx.create(db.collection('auditLogs').doc(),{action:'reward.fulfilled',redemptionId:record.id,
          restaurantId:user.restaurantId,actorUid:user.uid,role:user.role,createdAt:stamp()});
        hospitalityNotice(tx,db,record,'reward_fulfilled','redemption',['admin','waiter']);
        return {applied:true};
      });
    },
  };
}
