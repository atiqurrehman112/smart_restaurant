import { createHash } from 'node:crypto';
import { actor, input, validId, text, integer, fail, stamp, rate, activeSession } from './commerce_security.js';
import { staffActor, membership } from './staff_security.js';
import { hospitalityNotice } from './hospitality_notifications.js';

const hash = value => createHash('sha256').update(JSON.stringify(value)).digest('hex');
export function registered(auth) {
  const user = actor(auth);
  if (auth.token.email_verified !== true || auth.token.firebase?.sign_in_provider === 'anonymous') fail('permission-denied', 'Link and verify a registered customer account first.');
  return user;
}
export function eligiblePaid(order, receipt) {
  return order?.status === 'completed' && order.paymentStatus === 'paid'
    && receipt?.status === 'paid' && receipt.amountMinor === order.totalMinor && receipt.currency === order.currency;
}
export function createHospitalityService(db, { clock = Date.now } = {}) {
  return {
    async createWaiterRequest(auth, data) {
      const user = actor(auth);
      input(data, ['restaurantId','sessionId','type','message','key']);
      if (![data.restaurantId,data.sessionId,data.key].every(validId) || !['waiter','water','bill','other'].includes(data.type)) fail('invalid-argument', 'Choose a supported request and verified table session.');
      const message = text(data.message ?? '',240,true);
      if (data.type !== 'other' && message) fail('invalid-argument','Use Other assistance for a message.');
      await rate(db,user.uid,'assistance-create',8,clock());
      const fingerprint=hash([data.restaurantId,data.sessionId,data.type,message]);
      const attempt=db.doc(`_assistanceActions/${hash([user.uid,data.key])}`), ref=db.collection('waiterRequests').doc();
      const id=await db.runTransaction(async tx=>{
        const previous=(await tx.get(attempt)).data();
        if(previous){ if(previous.fingerprint!==fingerprint)fail('already-exists','This retry key belongs to another request.');return previous.requestId; }
        const dining=await activeSession(tx,db,user.uid,data.restaurantId,data.sessionId,clock());
        const lock=db.doc(`_assistanceLocks/${hash([user.uid,data.sessionId,data.type])}`), prior=(await tx.get(lock)).data();
        const old=prior ? (await tx.get(db.doc(`waiterRequests/${prior.requestId}`))).data() : null;
        const id=old && ['requested','acknowledged'].includes(old.status) ? old.id : ref.id;
        tx.create(attempt,{uid:user.uid,fingerprint,requestId:id,createdAt:stamp()});
        if(id!==ref.id)return id;
        const record={id,restaurantId:data.restaurantId,restaurantName:dining.restaurant.name,
          tableId:dining.session.tableId,tableLabel:dining.table.label,sessionId:data.sessionId,
          customerUid:user.uid,type:data.type,message,status:'requested',createdAt:stamp(),updatedAt:stamp()};
        tx.create(ref,record);tx.set(lock,{requestId:id});
        hospitalityNotice(tx,db,record,'assistance_requested','assistance',['admin','waiter']);
        return id;
      });
      return {requestId:id};
    },
    async updateWaiterRequest(auth,data) {
      input(data,['id','to']);
      if(!validId(data.id)||!['acknowledged','resolved','cancelled'].includes(data.to))fail('invalid-argument','Choose a valid request action.');
      const customer=data.to==='cancelled' ? actor(auth) : null;
      const staff=customer ? null : await staffActor(db,auth,['admin','waiter']);
      await rate(db,auth.uid,'assistance-action',60,clock());
      return db.runTransaction(async tx=>{
        if(staff)await membership(tx,db,staff);
        const ref=db.doc(`waiterRequests/${data.id}`), record=(await tx.get(ref)).data();
        if(!record || (customer ? record.customerUid!==customer.uid : record.restaurantId!==staff.restaurantId))fail('permission-denied','This request is not accessible to your account.');
        if(record.status===data.to)return {applied:false};
        const from=data.to==='resolved'?'acknowledged':'requested';
        if(record.status!==from)fail('failed-precondition','This request changed. Refresh before acting.');
        // Closing an existing request does not authorize a new dining session.
        tx.update(ref,{status:data.to,[`${data.to}At`]:stamp(),updatedAt:stamp(),
          ...(staff?{staffUid:staff.uid,staffRole:staff.role}:{})});
        tx.create(db.collection('auditLogs').doc(),{action:`assistance.${data.to}`,restaurantId:record.restaurantId,
          requestId:record.id,actorUid:auth.uid,role:staff?.role??'customer',createdAt:stamp()});
        hospitalityNotice(tx,db,record,`assistance_${data.to}`,'assistance',['admin','waiter']);
        return {applied:true};
      });
    },
    async submitCustomerReview(auth,data) {
      const user=registered(auth);input(data,['orderId','overall','ratings','comment']);
      if(!validId(data.orderId))fail('invalid-argument','Choose an eligible order.');
      const overall=integer(data.overall,5,1),comment=text(data.comment??'',1000,true),ratings=data.ratings??{};
      input(ratings,['food','service','cleanliness','ambience']);
      for(const value of Object.values(ratings))integer(value,5,1);
      const fingerprint=hash([data.orderId,overall,Object.entries(ratings).sort(([a],[b])=>a.localeCompare(b)),comment]);
      await rate(db,user.uid,'review',10,clock());
      return db.runTransaction(async tx=>{
        const ref=db.doc(`reviews/${data.orderId}`);
        const [orderDoc,payment,old]=await tx.getAll(db.doc(`orders/${data.orderId}`),db.doc(`restaurantPayments/${data.orderId}`),ref);
        const order=orderDoc.data();
        if(!order || order.customerUid!==user.uid)fail('permission-denied','Review only your own order.');
        if(!eligiblePaid(order,payment.data()))fail('failed-precondition','A completed and confirmed paid order is required.');
        if(old.exists){if(old.data().fingerprint!==fingerprint)fail('already-exists','This order already has a review.');return {reviewId:ref.id};}
        const statsRef=db.doc(`restaurantReviewStats/${order.restaurantId}`),stats=(await tx.get(statsRef)).data()??{count:0,sum:0,distribution:{},dimensions:{}};
        const dimensions={...stats.dimensions};
        for(const [name,value] of Object.entries(ratings))dimensions[name]={sum:(dimensions[name]?.sum??0)+value,count:(dimensions[name]?.count??0)+1};
        tx.create(ref,{id:ref.id,orderId:order.id,orderNumber:order.orderNumber,restaurantId:order.restaurantId,
          restaurantName:order.restaurantName,customerUid:user.uid,overall,ratings,comment,fingerprint,
          visibility:'private_management',createdAt:stamp()});
        tx.set(statsRef,{restaurantId:order.restaurantId,count:stats.count+1,sum:stats.sum+overall,
          distribution:{...stats.distribution,[overall]:(stats.distribution[overall]??0)+1},dimensions,updatedAt:stamp()});
        return {reviewId:ref.id};
      });
    },
  };
}
